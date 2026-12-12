import 'dart:async';

import 'package:eiscp/eiscp.dart';
import 'package:flutter/foundation.dart';

import 'net/bridge_transport.dart';
import 'net/platform.dart';
import 'settings.dart';

enum LinkStatus { idle, connecting, connected, failed }

/// Owns the connection to the receiver and its live state.
class ReceiverController extends ChangeNotifier {
  final Settings settings;
  ReceiverState state = ReceiverState();
  LinkStatus status = LinkStatus.idle;
  String? error;
  String? connectedTo;

  Transport? _t;
  StreamSubscription<String>? _sub;
  Timer? _retry;
  int _attempt = 0;
  bool _disposed = false;

  // Volume slider throttling: send at most one MVL every 120 ms.
  Timer? _volTimer;
  String? _pendingVol;

  /// Test hook: replaces the real network connection.
  final Future<Transport> Function()? connector;

  ReceiverController(this.settings, {this.connector}) {
    settings.addListener(_onSettings);
  }

  String _sig = '';
  String get _settingsSig =>
      '${settings.mode}|${settings.host}|${settings.bridgeUrl}';

  void _onSettings() {
    if (_settingsSig != _sig) connect();
  }

  Future<void> connect() async {
    _sig = _settingsSig;
    _retry?.cancel();
    await _drop();
    if (!settings.isConfigured) {
      status = LinkStatus.idle;
      notifyListeners();
      return;
    }
    status = LinkStatus.connecting;
    error = null;
    notifyListeners();
    try {
      final Transport t;
      if (connector != null) {
        t = await connector!();
        connectedTo = 'test';
      } else if (settings.mode == ConnectionMode.direct) {
        final parts = settings.host.split(':');
        t = await connectDirect(parts[0],
            parts.length > 1 ? int.tryParse(parts[1]) ?? eiscpPort : eiscpPort);
        connectedTo = settings.host;
      } else {
        final bt = await BridgeTransport.connect(settings.bridgeWs,
            host: settings.host.isEmpty ? null : settings.host);
        t = bt;
        connectedTo = bt.connectedHost ?? 'bridge';
      }
      if (_disposed) {
        await t.close();
        return;
      }
      _t = t;
      _attempt = 0;
      state = ReceiverState();
      status = LinkStatus.connected;
      notifyListeners();
      _sub = t.messages.listen((m) {
        if (state.apply(m)) notifyListeners();
      });
      t.done.then((_) {
        if (_t == t) _lost('Connection closed');
      });
      for (final q in Cmd.initialQueries) {
        t.send(q);
      }
    } catch (e) {
      _lost('$e');
    }
  }

  void _lost(String why) {
    _t = null;
    _sub?.cancel();
    status = LinkStatus.failed;
    error = why;
    notifyListeners();
    // Back off: 2s, 4s, 8s ... capped at 30s.
    final delay = Duration(seconds: (2 << _attempt.clamp(0, 4)).clamp(2, 30));
    _attempt++;
    _retry?.cancel();
    _retry = Timer(delay, () {
      if (!_disposed && status != LinkStatus.connected) connect();
    });
  }

  Future<void> _drop() async {
    final t = _t;
    _t = null;
    await _sub?.cancel();
    if (t != null) await t.close();
  }

  bool get connected => status == LinkStatus.connected;

  void send(String cmd) => _t?.send(cmd);

  /// Re-queries everything (e.g. when the app returns to the foreground).
  void refresh() {
    if (!connected) {
      connect();
      return;
    }
    for (final q in Cmd.initialQueries) {
      send(q);
    }
  }

  // ---- Main zone ----
  void setPower(bool on) => send(Cmd.power(on));
  void toggleMute() => send(Cmd.mute(!(state.muted ?? false)));
  void volumeUp() {
    if ((state.volume ?? 0) >= settings.volumeCap) return;
    send(Cmd.volumeUp);
  }

  void volumeDown() => send(Cmd.volumeDown);

  /// Sets volume while dragging; updates the UI immediately and throttles
  /// commands to the receiver.
  void setVolume(int v) {
    v = v.clamp(0, settings.volumeCap);
    state.volume = v;
    notifyListeners();
    _throttled(Cmd.volume(v));
  }

  void _throttled(String cmd) {
    _pendingVol = cmd;
    if (_volTimer != null) return;
    send(cmd);
    _pendingVol = null;
    _volTimer = Timer(const Duration(milliseconds: 120), () {
      _volTimer = null;
      if (_pendingVol != null) _throttled(_pendingVol!);
    });
  }

  void selectInput(String code) {
    if (state.power != true) setPower(true);
    send(Cmd.input(code));
  }

  void selectMode(String code) => send(Cmd.listeningMode(code));

  /// One tap: power on and switch to the Spotify player's input.
  void playSpotify() {
    final i = settings.spotifyInput;
    if (i != null) selectInput(i);
  }

  // ---- Zone 2 ----
  void z2SetPower(bool on) => send(Cmd.z2Power(on));
  void z2ToggleMute() => send(Cmd.z2Mute(!(state.z2Muted ?? false)));
  void z2SetVolume(int v) {
    v = v.clamp(0, settings.volumeCap);
    state.z2Volume = v;
    notifyListeners();
    _throttled(Cmd.z2Volume(v));
  }

  void z2Input(String code) {
    if (state.z2Power != true) z2SetPower(true);
    send(Cmd.z2Input(code));
  }

  @override
  void dispose() {
    _disposed = true;
    settings.removeListener(_onSettings);
    _retry?.cancel();
    _volTimer?.cancel();
    _drop();
    super.dispose();
  }
}
