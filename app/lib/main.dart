import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'settings.dart';
import 'spotify.dart';
import 'ui/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await Settings.load();
  final controller = ReceiverController(settings)..connect();
  SpotifyService? spotify;
  if (SpotifyService.supported) {
    spotify = SpotifyService();
    await spotify.load();
  }
  runApp(OnkyoApp(settings: settings, controller: controller, spotify: spotify));
}

class OnkyoApp extends StatelessWidget {
  final Settings settings;
  final ReceiverController controller;
  final SpotifyService? spotify;
  const OnkyoApp({super.key, required this.settings, required this.controller, this.spotify});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2F6FED);
    return MaterialApp(
      title: 'Onkyo Control',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: HomePage(settings: settings, controller: controller, spotify: spotify),
    );
  }
}
