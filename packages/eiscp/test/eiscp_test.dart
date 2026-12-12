import 'dart:convert';
import 'dart:io';

import 'package:eiscp/eiscp.dart';
import 'package:eiscp/io.dart';
import 'package:test/test.dart';

List<int> reply(String m) {
  // Receivers terminate replies with EOF + CR LF.
  final data = latin1.encode('!1$m\x1A\r\n');
  return [
    ...ascii.encode('ISCP'), 0, 0, 0, 16, 0, 0, 0, data.length, 1, 0, 0, 0,
    ...data,
  ];
}

void main() {
  test('encodes a packet per the eISCP spec', () {
    final p = encodePacket('PWR01');
    expect(ascii.decode(p.sublist(0, 4)), 'ISCP');
    expect(p.sublist(4, 8), [0, 0, 0, 16]);
    expect(p.sublist(8, 12), [0, 0, 0, 8]); // "!1PWR01\r"
    expect(p[12], 1);
    expect(latin1.decode(p.sublist(16)), '!1PWR01\r');
  });

  test('decodes split and concatenated packets', () {
    final d = PacketDecoder();
    final bytes = [...reply('PWR01'), ...reply('MVL2A'), ...reply('SLI10')];
    final out = <String>[];
    for (var i = 0; i < bytes.length; i += 7) {
      out.addAll(d.add(bytes.sublist(i, (i + 7).clamp(0, bytes.length))));
    }
    expect(out, ['PWR01', 'MVL2A', 'SLI10']);
  });

  test('resyncs after garbage', () {
    final d = PacketDecoder();
    expect(d.add([1, 2, 3, ...reply('AMT01')]), ['AMT01']);
  });

  test('state applies messages', () {
    final s = ReceiverState();
    expect(s.apply('PWR01'), isTrue);
    expect(s.apply('PWR01'), isFalse);
    s.apply('MVL2A');
    s.apply('SLI24');
    s.apply('TUN08750');
    s.apply('LMD0C');
    expect(s.power, isTrue);
    expect(s.volume, 42);
    expect(s.inputLabel, 'FM');
    expect(s.isTuner, isTrue);
    expect(s.frequencyLabel, '87.50 MHz');
    expect(s.modeLabel, 'All Ch Stereo');
    expect(s.apply('MVLN/A'), isFalse);
  });

  test('command builders', () {
    expect(Cmd.volume(42), 'MVL2A');
    expect(Cmd.preset(12), 'PRS0C');
    expect(Cmd.tuneFm(101.1), 'TUN10110');
    expect(Cmd.tuneAm(1080), 'TUN01080');
  });

  test('parses discovery reply', () {
    final r = DiscoveryReply.parse('ECNTX-NR709/60128/DX/0009B0123456', '10.0.0.5')!;
    expect(r.model, 'TX-NR709');
    expect(r.port, 60128);
    expect(r.id, '0009B0123456');
  });

  test('TCP transport round trip against a fake receiver', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((client) {
      final d = PacketDecoder();
      client.listen((b) {
        for (final m in d.add(b)) {
          if (m == 'PWRQSTN') client.add(reply('PWR01'));
        }
      });
    });
    final t = await TcpTransport.connect('127.0.0.1', port: server.port);
    final first = t.messages.first;
    t.send('PWRQSTN');
    expect(await first, 'PWR01');
    await t.close();
    await server.close();
  });
}
