import 'catalog.dart';

/// Snapshot of what we know about the receiver. Fields are null until the
/// receiver reports them.
class ReceiverState {
  bool? power;
  int? volume;
  bool? muted;
  String? input;
  String? listeningMode;

  bool? z2Power;
  int? z2Volume;
  bool? z2Muted;
  String? z2Input;

  /// Raw tuner frequency digits, e.g. `08750`.
  String? tunerFrequency;
  int? preset;

  String? title;
  String? artist;
  String? album;

  /// NST status: 'P' play, 'S' stop, 'p' pause, 'F' FF, 'R' REW.
  String? playStatus;

  ReceiverState copy() => ReceiverState()
    ..power = power
    ..volume = volume
    ..muted = muted
    ..input = input
    ..listeningMode = listeningMode
    ..z2Power = z2Power
    ..z2Volume = z2Volume
    ..z2Muted = z2Muted
    ..z2Input = z2Input
    ..tunerFrequency = tunerFrequency
    ..preset = preset
    ..title = title
    ..artist = artist
    ..album = album
    ..playStatus = playStatus;

  bool get isTuner => input == '24' || input == '25' || input == '26';
  bool get isNetwork => input == '2B' || input == '29' || input == '2C' || input == '2A';

  /// Human-readable tuner frequency, e.g. "87.50 MHz" or "1080 kHz".
  String? get frequencyLabel {
    final f = tunerFrequency;
    if (f == null) return null;
    final n = int.tryParse(f);
    if (n == null) return f;
    if (input == '25' || n < 5000 && n > 400) {
      return '$n kHz';
    }
    return '${(n / 100).toStringAsFixed(2)} MHz';
  }

  String get inputLabel => input == null ? '—' : labelFor(inputs, input!);
  String get modeLabel =>
      listeningMode == null ? '—' : labelFor(listeningModes, listeningMode!);

  /// Applies one message from the receiver (e.g. `MVL2A`). Returns true if
  /// anything changed.
  bool apply(String msg) {
    if (msg.length < 3) return false;
    final cmd = msg.substring(0, 3);
    final arg = msg.substring(3);
    if (arg == 'N/A') return false;
    switch (cmd) {
      case 'PWR':
        return _set(() => power, (v) => power = v, arg == '01');
      case 'MVL':
        final v = int.tryParse(arg, radix: 16);
        return v != null && _set(() => volume, (x) => volume = x, v);
      case 'AMT':
        return _set(() => muted, (v) => muted = v, arg == '01');
      case 'SLI':
        return _set(() => input, (v) => input = v, arg.toUpperCase());
      case 'LMD':
        return _set(() => listeningMode, (v) => listeningMode = v, arg.toUpperCase());
      case 'ZPW':
        return _set(() => z2Power, (v) => z2Power = v, arg == '01');
      case 'ZVL':
        final v = int.tryParse(arg, radix: 16);
        return v != null && _set(() => z2Volume, (x) => z2Volume = x, v);
      case 'ZMT':
        return _set(() => z2Muted, (v) => z2Muted = v, arg == '01');
      case 'SLZ':
        return _set(() => z2Input, (v) => z2Input = v, arg.toUpperCase());
      case 'TUN':
        return _set(() => tunerFrequency, (v) => tunerFrequency = v, arg);
      case 'PRS':
        final v = int.tryParse(arg, radix: 16);
        return v != null && _set(() => preset, (x) => preset = x, v);
      case 'NTI':
        return _set(() => title, (v) => title = v, arg);
      case 'NAT':
        return _set(() => artist, (v) => artist = v, arg);
      case 'NAL':
        return _set(() => album, (v) => album = v, arg);
      case 'NST':
        return arg.isNotEmpty && _set(() => playStatus, (v) => playStatus = v, arg[0]);
    }
    return false;
  }

  static bool _set<T>(T? Function() get, void Function(T) set, T value) {
    if (get() == value) return false;
    set(value);
    return true;
  }
}
