import 'package:eiscp/eiscp.dart';

const bool supportsDirect = false;

Future<Transport> connectDirect(String host, int port) =>
    throw UnsupportedError('Browsers cannot open TCP connections; use the bridge.');

Future<List<DiscoveryReply>> discoverDirect() async => const [];
