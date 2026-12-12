/// Onkyo eISCP protocol: framing, command catalogue and receiver state.
///
/// This library has no `dart:io` dependency so it can be used on the web.
/// Use `package:eiscp/io.dart` for TCP transport and LAN discovery.
library;

export 'src/packet.dart';
export 'src/catalog.dart';
export 'src/state.dart';
export 'src/transport.dart';
