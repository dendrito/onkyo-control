import 'package:eiscp/eiscp.dart';
import 'package:eiscp/io.dart' as io;

const bool supportsDirect = true;

Future<Transport> connectDirect(String host, int port) =>
    io.TcpTransport.connect(host, port: port);

Future<List<DiscoveryReply>> discoverDirect() => io.discover();
