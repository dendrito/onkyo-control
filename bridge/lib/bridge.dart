import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eiscp/eiscp.dart';
import 'package:eiscp/io.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_static/shelf_static.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef Log = void Function(String);

/// One shared TCP connection to a receiver, fanned out to every browser.
///
/// The receiver broadcasts every state change to all connected clients, so
/// sharing one connection keeps every browser in sync and stays well under
/// the receiver's small connection limit.
class ReceiverLink {
  final String host;
  final int port;
  final Log log;
  final _out = StreamController<String>.broadcast();
  final _status = StreamController<bool>.broadcast();
  TcpTransport? _t;
  Future<void>? _connecting;
  bool _closed = false;
  bool get connected => _t != null;

  ReceiverLink(this.host, {this.port = eiscpPort, required this.log});

  Stream<String> get messages => _out.stream;
  Stream<bool> get status => _status.stream;

  Future<void> ensureConnected() {
    if (_t != null) return Future.value();
    return _connecting ??= _connect().whenComplete(() => _connecting = null);
  }

  Future<void> _connect() async {
    try {
      final t = await TcpTransport.connect(host, port: port);
      _t = t;
      log('Connected to receiver $host:$port');
      _status.add(true);
      t.messages.listen(_out.add);
      t.done.then((_) {
        if (_t == t) _t = null;
        log('Receiver $host disconnected');
        _status.add(false);
        if (!_closed) {
          Timer(const Duration(seconds: 3), () => ensureConnected().catchError((_) {}));
        }
      });
    } catch (e) {
      log('Cannot reach receiver $host:$port ($e)');
      _status.add(false);
      rethrow;
    }
  }

  Future<void> send(String cmd) async {
    await ensureConnected();
    _t?.send(cmd);
  }

  Future<void> close() async {
    _closed = true;
    await _t?.close();
  }
}

/// Only plain ISCP commands are forwarded (3 upper-case letters + args).
final _validCommand = RegExp(r'^[A-Z0-9]{3}[\x20-\x7E]{0,80}$');

class Bridge {
  String? defaultHost;
  final String? webRoot;
  final Log log;
  final Future<List<DiscoveryReply>> Function() discoverFn;
  final _links = <String, ReceiverLink>{};

  Bridge({this.defaultHost, this.webRoot, Log? log, Future<List<DiscoveryReply>> Function()? discoverFn})
      : log = log ?? print,
        discoverFn = discoverFn ?? discover;

  ReceiverLink linkFor(String host) {
    final parts = host.split(':');
    final port = parts.length > 1 ? int.tryParse(parts[1]) ?? eiscpPort : eiscpPort;
    return _links.putIfAbsent(host, () => ReceiverLink(parts[0], port: port, log: log));
  }

  Future<String?> resolveHost(String? requested) async {
    if (requested != null && requested.isNotEmpty) return requested;
    if (defaultHost != null) return defaultHost;
    final found = await discoverFn();
    if (found.isNotEmpty) {
      defaultHost = found.first.host;
      log('Discovered ${found.first.model} at ${found.first.host}');
    }
    return defaultHost;
  }

  Handler get handler {
    final r = Router();

    r.get('/api/discover', (Request req) async {
      final found = await discoverFn();
      return _json(found.map((d) => d.toJson()).toList());
    });

    r.get('/api/config', (Request req) => _json({'receiver': defaultHost}));

    // Simple HTTP control for shortcuts/automations:
    //   GET /api/cmd/PWR01   GET /api/cmd/MVLQSTN?host=10.0.0.5
    // Returns the receiver's replies seen within 400 ms.
    r.get('/api/cmd/<cmd>', (Request req, String cmd) async {
      cmd = Uri.decodeComponent(cmd);
      if (!_validCommand.hasMatch(cmd)) return Response.badRequest(body: 'bad command');
      final host = await resolveHost(req.url.queryParameters['host']);
      if (host == null) return Response(503, body: 'no receiver found');
      final link = linkFor(host);
      final replies = <String>[];
      final sub = link.messages.listen(replies.add);
      try {
        await link.send(cmd);
      } catch (e) {
        await sub.cancel();
        return Response(502, body: 'receiver unreachable: $e');
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await sub.cancel();
      return _json({'sent': cmd, 'replies': replies});
    });

    r.get('/ws', webSocketHandler((WebSocketChannel ws, String? _) async {
      // The host comes in the first message: {"host": "..."} or {} for default.
      StreamSubscription<String>? recvSub;
      StreamSubscription<bool>? statusSub;
      ReceiverLink? link;
      ws.stream.listen((raw) async {
        if (raw is! String) return;
        if (link == null) {
          String? requested;
          try {
            requested = (jsonDecode(raw) as Map)['host'] as String?;
          } catch (_) {}
          final host = await resolveHost(requested);
          if (host == null) {
            ws.sink.add(jsonEncode({'error': 'No receiver found on the network'}));
            await ws.sink.close();
            return;
          }
          final l = link = linkFor(host);
          recvSub = l.messages.listen(ws.sink.add);
          statusSub = l.status.listen((ok) => ws.sink.add(jsonEncode({'connected': ok, 'host': host})));
          final wasConnected = l.connected;
          try {
            await l.ensureConnected();
            // A fresh connection already announced itself via [status].
            if (wasConnected) ws.sink.add(jsonEncode({'connected': true, 'host': host}));
          } catch (e) {
            ws.sink.add(jsonEncode({'connected': false, 'host': host, 'error': '$e'}));
          }
          return;
        }
        if (_validCommand.hasMatch(raw)) {
          link!.send(raw).catchError((_) {});
        }
      }, onDone: () {
        recvSub?.cancel();
        statusSub?.cancel();
      });
    }));

    final api = const Pipeline().addMiddleware(_cors()).addHandler(r.call);
    if (webRoot == null || !Directory(webRoot!).existsSync()) return api;
    final files = createStaticHandler(webRoot!, defaultDocument: 'index.html');
    return Cascade().add(api).add(files).handler;
  }

  Future<void> close() async {
    for (final l in _links.values) {
      await l.close();
    }
  }
}

Response _json(Object o) =>
    Response.ok(jsonEncode(o), headers: {'content-type': 'application/json'});

Middleware _cors() => (inner) => (req) async {
      if (req.method == 'OPTIONS') {
        return Response.ok('', headers: _corsHeaders);
      }
      final res = await inner(req);
      return res.change(headers: _corsHeaders);
    };

const _corsHeaders = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, OPTIONS',
};
