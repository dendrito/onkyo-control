import 'dart:async';

/// A connection that carries ISCP messages (without the "!1" prefix).
///
/// Implementations: [TcpTransport] (native, direct to the receiver) and a
/// WebSocket transport that talks to the bridge (web).
abstract class Transport {
  /// Messages received from the receiver, e.g. `PWR01`.
  Stream<String> get messages;

  /// Completes when the connection closes, for any reason.
  Future<void> get done;

  void send(String command);

  Future<void> close();
}
