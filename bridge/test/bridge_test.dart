import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eiscp/eiscp.dart';
import 'package:onkyo_bridge/bridge.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';

List<int> reply(String m) {
  final data = latin1.encode('!1$m\x1A\r\n');
  return [...ascii.encode('ISCP'), 0, 0, 0, 16, 0, 0, 0, data.length, 1, 0, 0, 0, ...data];
}

void main() {
  late ServerSocket fake;
  late HttpServer http;
  late Bridge bridge;
  final seen = <String>[];

  setUp(() async {
    fake = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    fake.listen((c) {
      final d = PacketDecoder();
      c.listen((b) {
        for (final m in d.add(b)) {
          seen.add(m);
          if (m == 'PWR01') c.add(reply('PWR01'));
          if (m == 'MVLQSTN') c.add(reply('MVL20'));
        }
      });
    });
    bridge = Bridge(
      defaultHost: '127.0.0.1:${fake.port}',
      log: (_) {},
      discoverFn: () async => [],
    );
    http = await io.serve(bridge.handler, '127.0.0.1', 0);
  });

  tearDown(() async {
    await bridge.close();
    await http.close(force: true);
    await fake.close();
  });

  test('WebSocket relays commands and replies', () async {
    final ws = IOWebSocketChannel.connect('ws://127.0.0.1:${http.port}/ws');
    final msgs = StreamIterator(ws.stream.cast<String>());
    ws.sink.add('{}');
    expect(await msgs.moveNext(), isTrue);
    expect(jsonDecode(msgs.current)['connected'], isTrue);
    ws.sink.add('PWR01');
    expect(await msgs.moveNext(), isTrue);
    expect(msgs.current, 'PWR01');
    ws.sink.add('bad command; rm -rf');
    await ws.sink.close();
  });

  test('HTTP command endpoint', () async {
    final c = HttpClient();
    final req = await c.getUrl(Uri.parse('http://127.0.0.1:${http.port}/api/cmd/MVLQSTN'));
    final res = await req.close();
    final body = jsonDecode(await res.transform(utf8.decoder).join());
    expect(body['replies'], contains('MVL20'));
    c.close();
  });
}
