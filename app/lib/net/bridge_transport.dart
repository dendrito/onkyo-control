import 'dart:async';
import 'dart:convert';

import 'package:eiscp/eiscp.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

/// Talks to the receiver through the bridge's WebSocket (/ws).
class BridgeTransport implements Transport {
  final WebSocketChannel _ch;
  final _messages = StreamController<String>.broadcast();
  final _done = Completer<void>();
  String? connectedHost;

  BridgeTransport._(this._ch);

  /// Connects and waits until the bridge reports the receiver reachable.
  static Future<BridgeTransport> connect(Uri wsUrl, {String? host}) async {
    final ch = WebSocketChannel.connect(wsUrl);
    await ch.ready.timeout(const Duration(seconds: 6));
    final t = BridgeTransport._(ch);
    final ready = Completer<void>();
    ch.stream.listen((raw) {
      if (raw is! String) return;
      if (raw.startsWith('{')) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        if (j['connected'] == true) {
          t.connectedHost = j['host'] as String?;
          if (!ready.isCompleted) ready.complete();
        } else if (!ready.isCompleted) {
          ready.completeError(j['error'] ?? 'Receiver unreachable from the bridge');
        } else {
          // Bridge lost the receiver: close so the app reconnects.
          t.close();
        }
        return;
      }
      t._messages.add(raw);
    }, onDone: t._finish, onError: (_) => t._finish());
    ch.sink.add(jsonEncode({if (host != null && host.isNotEmpty) 'host': host}));
    try {
      await ready.future.timeout(const Duration(seconds: 8));
    } catch (_) {
      await t.close();
      rethrow;
    }
    return t;
  }

  /// Asks the bridge to scan the LAN for receivers.
  static Future<List<DiscoveryReply>> discover(Uri httpBase) async {
    Future<List<DiscoveryReply>> once() async {
      final res = await http
          .get(httpBase.resolve('/api/discover'))
          .timeout(const Duration(seconds: 8));
      return (jsonDecode(res.body) as List)
          .map((e) => DiscoveryReply.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final first = await once();
    if (first.isNotEmpty) return first;
    // The ESP32 bridge scans in the background; ask again shortly.
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    return once();
  }

  void _finish() {
    if (!_done.isCompleted) _done.complete();
    if (!_messages.isClosed) _messages.close();
  }

  @override
  Stream<String> get messages => _messages.stream;

  @override
  Future<void> get done => _done.future;

  @override
  void send(String command) {
    if (!_done.isCompleted) _ch.sink.add(command);
  }

  @override
  Future<void> close() async {
    await _ch.sink.close();
    _finish();
  }
}
