import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'net/platform.dart';

enum ConnectionMode { direct, bridge }

/// User settings, persisted on the device.
class Settings extends ChangeNotifier {
  ConnectionMode mode;
  String host; // Receiver IP for direct mode, optional override for bridge.
  String bridgeUrl; // e.g. http://192.168.1.10:8080
  int volumeCap; // Highest volume the app will send (0-100).
  String? spotifyInput; // Input code used for the Spotify shortcut.

  Settings._(this.mode, this.host, this.bridgeUrl, this.volumeCap, this.spotifyInput);

  static Future<Settings> load() async {
    final p = await SharedPreferences.getInstance();
    final defaultBridge = kIsWeb ? Uri.base.origin : '';
    final modeName = p.getString('mode');
    return Settings._(
      !supportsDirect
          ? ConnectionMode.bridge
          : ConnectionMode.values.firstWhere((m) => m.name == modeName,
              orElse: () => ConnectionMode.direct),
      p.getString('host') ?? '',
      p.getString('bridgeUrl') ?? defaultBridge,
      p.getInt('volumeCap') ?? 70,
      p.getString('spotifyInput'),
    );
  }

  bool get isConfigured =>
      mode == ConnectionMode.direct ? host.isNotEmpty : bridgeUrl.isNotEmpty;

  Uri get bridgeHttp => Uri.parse(bridgeUrl.contains('://') ? bridgeUrl : 'http://$bridgeUrl');

  Uri get bridgeWs {
    final h = bridgeHttp;
    return h.replace(scheme: h.scheme == 'https' ? 'wss' : 'ws', path: '/ws');
  }

  Future<void> update({
    ConnectionMode? mode,
    String? host,
    String? bridgeUrl,
    int? volumeCap,
    String? spotifyInput,
    bool clearSpotify = false,
  }) async {
    if (mode != null) this.mode = mode;
    if (host != null) this.host = host.trim();
    if (bridgeUrl != null) this.bridgeUrl = bridgeUrl.trim();
    if (volumeCap != null) this.volumeCap = volumeCap;
    if (spotifyInput != null) this.spotifyInput = spotifyInput;
    if (clearSpotify) this.spotifyInput = null;
    final p = await SharedPreferences.getInstance();
    await p.setString('mode', this.mode.name);
    await p.setString('host', this.host);
    await p.setString('bridgeUrl', this.bridgeUrl);
    await p.setInt('volumeCap', this.volumeCap);
    if (this.spotifyInput == null) {
      await p.remove('spotifyInput');
    } else {
      await p.setString('spotifyInput', this.spotifyInput!);
    }
    notifyListeners();
  }
}
