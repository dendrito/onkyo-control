import 'dart:async';

import 'package:eiscp/eiscp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onkyo_control/controller.dart';
import 'package:onkyo_control/main.dart';
import 'package:onkyo_control/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pretends to be a TX-NR709: answers queries and echoes state changes.
class FakeReceiver implements Transport {
  final _out = StreamController<String>.broadcast();
  final sent = <String>[];
  final _state = {'PWR': '01', 'MVL': '28', 'AMT': '00', 'SLI': '10', 'LMD': '00'};

  @override
  Stream<String> get messages => _out.stream;
  @override
  Future<void> get done => Completer<void>().future;
  @override
  Future<void> close() async {}

  @override
  void send(String cmd) {
    sent.add(cmd);
    final key = cmd.substring(0, 3);
    final arg = cmd.substring(3);
    if (arg == 'QSTN') {
      final v = _state[key];
      scheduleMicrotask(() => _out.add('$key${v ?? 'N/A'}'));
    } else if (_state.containsKey(key) && arg.length == 2) {
      _state[key] = arg;
      scheduleMicrotask(() => _out.add(cmd));
    }
  }
}

void main() {
  testWidgets('shows receiver state and sends commands', (tester) async {
    SharedPreferences.setMockInitialValues({'mode': 'direct', 'host': '10.0.0.5', 'spotifyInput': '03'});
    final settings = await Settings.load();
    final fake = FakeReceiver();
    final c = ReceiverController(settings, connector: () async => fake);
    await tester.runAsync(() async {
      await c.connect();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpWidget(OnkyoApp(settings: settings, controller: c));
    await tester.pump();

    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('40'), findsOneWidget); // 0x28
    expect(find.text('On'), findsOneWidget);

    await tester.tap(find.text('GAME'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump();
    expect(fake.sent, contains('SLI02'));

    await tester.tap(find.textContaining('Spotify'));
    expect(fake.sent, contains('SLI03'));

    await tester.tap(find.byTooltip('Mute'));
    expect(fake.sent, contains('AMT01'));

    // Volume never exceeds the configured cap (70).
    c.setVolume(99);
    expect(fake.sent.last, 'MVL46');
    c.dispose();
  });
}
