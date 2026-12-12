import 'dart:convert';
import 'dart:typed_data';

/// eISCP default TCP/UDP port.
const int eiscpPort = 60128;

/// Wraps an ISCP command (e.g. `PWR01`) in an eISCP packet.
///
/// Layout: "ISCP" | header size (u32 BE, 16) | data size (u32 BE) |
/// version (1) | 3 reserved bytes | "!" + unit type + command + "\r".
/// Unit type `1` addresses a receiver; `x` is used for discovery broadcasts.
Uint8List encodePacket(String command, {String unitType = '1'}) {
  final data = latin1.encode('!$unitType$command\r');
  final out = BytesBuilder();
  out.add(ascii.encode('ISCP'));
  final sizes = ByteData(8)
    ..setUint32(0, 16)
    ..setUint32(4, data.length);
  out.add(sizes.buffer.asUint8List());
  out.add([1, 0, 0, 0]);
  out.add(data);
  return out.toBytes();
}

/// Incrementally decodes eISCP packets from a TCP byte stream.
///
/// Feed raw bytes with [add]; it returns the ISCP messages (e.g. `PWR01`)
/// that are complete so far. Handles packets split across reads and
/// several packets in one read.
class PacketDecoder {
  final _buf = BytesBuilder(copy: false);
  Uint8List _pending = Uint8List(0);

  List<String> add(List<int> bytes) {
    _buf.add(_pending);
    _buf.add(bytes);
    var data = _buf.takeBytes();
    final out = <String>[];
    var offset = 0;
    while (true) {
      // Resync to the next "ISCP" magic.
      final start = _indexOfMagic(data, offset);
      if (start < 0) {
        // Keep up to 3 trailing bytes that may be the start of a magic.
        offset = data.length - 3 < offset ? offset : data.length - 3;
        break;
      }
      offset = start;
      if (data.length - offset < 16) break;
      final bd = ByteData.sublistView(data, offset, offset + 16);
      final headerSize = bd.getUint32(4);
      final dataSize = bd.getUint32(8);
      if (headerSize < 16 || headerSize > 64) {
        offset += 4; // Corrupt header; skip the magic and resync.
        continue;
      }
      final end = offset + headerSize + dataSize;
      if (data.length < end) break;
      final msg = decodeMessage(data.sublist(offset + headerSize, end));
      if (msg != null) out.add(msg);
      offset = end;
    }
    _pending = offset >= data.length
        ? Uint8List(0)
        : Uint8List.fromList(data.sublist(offset < 0 ? 0 : offset));
    return out;
  }

  static int _indexOfMagic(Uint8List d, int from) {
    for (var i = from; i + 3 < d.length; i++) {
      if (d[i] == 0x49 && d[i + 1] == 0x53 && d[i + 2] == 0x43 && d[i + 3] == 0x50) {
        return i;
      }
    }
    return -1;
  }
}

/// Extracts the ISCP message from a packet payload such as
/// `!1PWR01\x1A\r\n`, returning `PWR01`. Returns null if malformed.
String? decodeMessage(List<int> payload) {
  var s = latin1.decode(payload, allowInvalid: true);
  if (s.length < 3 || s[0] != '!') return null;
  s = s.substring(2); // Drop "!" and unit type.
  // Strip terminators: EOF (0x1A), CR, LF, NUL.
  var end = s.length;
  while (end > 0) {
    final c = s.codeUnitAt(end - 1);
    if (c == 0x1A || c == 0x0D || c == 0x0A || c == 0x00) {
      end--;
    } else {
      break;
    }
  }
  s = s.substring(0, end);
  final eof = s.indexOf('\x1A');
  if (eof >= 0) s = s.substring(0, eof);
  return s.length >= 3 ? s : null;
}

/// Parses a discovery reply such as
/// `ECNTX-NR709/60128/DX/0009B0123456` into its parts.
class DiscoveryReply {
  final String model;
  final int port;
  final String region;
  final String id;
  final String host;
  const DiscoveryReply({
    required this.model,
    required this.port,
    required this.region,
    required this.id,
    required this.host,
  });

  static DiscoveryReply? parse(String message, String host) {
    if (!message.startsWith('ECN')) return null;
    final parts = message.substring(3).split('/');
    if (parts.length < 4) return null;
    return DiscoveryReply(
      model: parts[0],
      port: int.tryParse(parts[1]) ?? eiscpPort,
      region: parts[2],
      id: parts[3].trim(),
      host: host,
    );
  }

  Map<String, Object> toJson() =>
      {'model': model, 'port': port, 'region': region, 'id': id, 'host': host};

  static DiscoveryReply fromJson(Map<String, dynamic> j) => DiscoveryReply(
        model: j['model'] as String,
        port: j['port'] as int,
        region: j['region'] as String,
        id: j['id'] as String,
        host: j['host'] as String,
      );
}
