// Picks the native (dart:io) implementation where available, otherwise the
// web stub. The web build reaches the receiver only through the bridge.
export 'platform_web.dart' if (dart.library.io) 'platform_io.dart';
