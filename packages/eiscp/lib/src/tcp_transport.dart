import 'dart:async';
import 'dart:io';

import 'packet.dart';
import 'transport.dart';

/// Direct TCP connection to a receiver on the LAN.
class TcpTransport implements Transport {
  final Socket _socket;
  final _decoder = PacketDecoder();
  final _messages = StreamController<String>.broadcast();
  final _done = Completer<void>();

  TcpTransport._(this._socket) {
    _socket.listen(
      (bytes) {
        for (final m in _decoder.add(bytes)) {
          _messages.add(m);
        }
      },
      onError: (_) => _finish(),
      onDone: _finish,
      cancelOnError: true,
    );
  }

  static Future<TcpTransport> connect(String host,
      {int port = eiscpPort, Duration timeout = const Duration(seconds: 5)}) async {
    final s = await Socket.connect(host, port, timeout: timeout);
    s.setOption(SocketOption.tcpNoDelay, true);
    return TcpTransport._(s);
  }

  void _finish() {
    if (!_done.isCompleted) _done.complete();
    _messages.close();
  }

  @override
  Stream<String> get messages => _messages.stream;

  @override
  Future<void> get done => _done.future;

  @override
  void send(String command) {
    if (_done.isCompleted) return;
    _socket.add(encodePacket(command));
  }

  @override
  Future<void> close() async {
    await _socket.close();
    _socket.destroy();
    _finish();
  }
}
