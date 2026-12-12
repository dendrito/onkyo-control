import 'dart:io';

import 'package:args/args.dart';
import 'package:onkyo_bridge/bridge.dart';
import 'package:shelf/shelf_io.dart' as io;

Future<void> main(List<String> argv) async {
  final p = ArgParser()
    ..addOption('receiver', abbr: 'r', help: 'Receiver IP (default: auto-discover)')
    ..addOption('port', abbr: 'p', defaultsTo: '8080', help: 'HTTP port')
    ..addOption('bind', defaultsTo: '0.0.0.0', help: 'Address to listen on')
    ..addOption('web', abbr: 'w', help: 'Folder with the built webapp (app/build/web)')
    ..addFlag('help', abbr: 'h', negatable: false);
  final a = p.parse(argv);
  if (a['help'] as bool) {
    stdout.writeln('Onkyo Control bridge\n\n${p.usage}');
    return;
  }
  final web = a['web'] as String? ??
      [
        'web', // next to the compiled binary
        '../app/build/web', // running from bridge/
      ].firstWhere((d) => Directory(d).existsSync(), orElse: () => '');
  final bridge = Bridge(
    defaultHost: a['receiver'] as String?,
    webRoot: web.isEmpty ? null : web,
  );
  final server = await io.serve(bridge.handler, a['bind'] as String, int.parse(a['port'] as String));
  stdout.writeln('Onkyo bridge listening on http://${server.address.host}:${server.port}');
  stdout.writeln(web.isEmpty ? 'No webapp folder found; API and WebSocket only.' : 'Serving webapp from $web');
  stdout.writeln(bridge.defaultHost != null
      ? 'Receiver: ${bridge.defaultHost}'
      : 'Receiver: auto-discover on first use');
}
