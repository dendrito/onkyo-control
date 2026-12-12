import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'packet.dart';

/// Finds Onkyo/Integra/Pioneer eISCP devices on the LAN by UDP broadcast.
Future<List<DiscoveryReply>> discover(
    {Duration timeout = const Duration(seconds: 2)}) async {
  final found = <String, DiscoveryReply>{};
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  socket.broadcastEnabled = true;
  final decoder = PacketDecoder();
  final sub = socket.listen((event) {
    if (event != RawSocketEvent.read) return;
    final dg = socket.receive();
    if (dg == null) return;
    for (final m in decoder.add(dg.data)) {
      final r = DiscoveryReply.parse(m, dg.address.address);
      if (r != null) found[r.host] = r;
    }
  });

  final query = encodePacket('ECNQSTN', unitType: 'x');
  final targets = <InternetAddress>{InternetAddress('255.255.255.255')};
  // Also send to each interface's subnet broadcast (assumes /24), which
  // some routers and macOS need.
  try {
    for (final iface in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      for (final a in iface.addresses) {
        final b = Uint8List.fromList(a.rawAddress)..[3] = 255;
        targets.add(InternetAddress.fromRawAddress(b));
      }
    }
  } catch (_) {}
  for (var i = 0; i < 2; i++) {
    for (final t in targets) {
      try {
        socket.send(query, t, eiscpPort);
      } catch (_) {}
    }
    await Future<void>.delayed(timeout ~/ 2);
  }
  await sub.cancel();
  socket.close();
  return found.values.toList();
}
