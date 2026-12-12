import 'package:material_ui/material_ui.dart';

import 'controller.dart';
import 'settings.dart';
import 'ui/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await Settings.load();
  final controller = ReceiverController(settings)..connect();
  runApp(OnkyoApp(settings: settings, controller: controller));
}

class OnkyoApp extends StatelessWidget {
  final Settings settings;
  final ReceiverController controller;
  const OnkyoApp({super.key, required this.settings, required this.controller});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2F6FED);
    return MaterialApp(
      title: 'Onkyo Control',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: HomePage(settings: settings, controller: controller),
    );
  }
}
