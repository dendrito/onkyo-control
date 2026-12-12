import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../settings.dart';
import '../spotify.dart';
import 'main_zone.dart';
import 'media.dart';
import 'settings_page.dart';
import 'tuner.dart';
import 'zone2.dart';

class HomePage extends StatefulWidget {
  final Settings settings;
  final ReceiverController controller;
  final SpotifyService? spotify;
  const HomePage({super.key, required this.settings, required this.controller, this.spotify});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.settings.isConfigured) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSettings());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) widget.controller.refresh();
  }

  void _openSettings() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SettingsPage(
          settings: widget.settings, controller: widget.controller, spotify: widget.spotify)));

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final pages = [
          MainZonePage(c: c),
          TunerPage(c: c),
          MediaPage(c: c, spotify: widget.spotify),
          Zone2Page(c: c),
        ];
        return Scaffold(
          appBar: AppBar(
            title: const Text('TX-NR709'),
            actions: [
              _StatusChip(c: c, onTap: c.connect),
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: _openSettings,
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: !widget.settings.isConfigured
                    ? _NotConfigured(onSetup: _openSettings)
                    : pages[_tab],
              ),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.speaker_outlined), selectedIcon: Icon(Icons.speaker), label: 'Main'),
              NavigationDestination(icon: Icon(Icons.radio_outlined), selectedIcon: Icon(Icons.radio), label: 'Tuner'),
              NavigationDestination(icon: Icon(Icons.queue_music_outlined), selectedIcon: Icon(Icons.queue_music), label: 'Music'),
              NavigationDestination(icon: Icon(Icons.meeting_room_outlined), selectedIcon: Icon(Icons.meeting_room), label: 'Zone 2'),
            ],
          ),
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  final ReceiverController c;
  final VoidCallback onTap;
  const _StatusChip({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (c.status) {
      LinkStatus.connected => ('Connected', Colors.green),
      LinkStatus.connecting => ('Connecting…', Colors.orange),
      LinkStatus.failed => ('Offline', Colors.red),
      LinkStatus.idle => ('Not set up', Colors.grey),
    };
    return Tooltip(
      message: c.error ?? c.connectedTo ?? '',
      child: ActionChip(
        avatar: Icon(Icons.circle, size: 12, color: color),
        label: Text(label),
        onPressed: c.connected ? null : onTap,
      ),
    );
  }
}

class _NotConfigured extends StatelessWidget {
  final VoidCallback onSetup;
  const _NotConfigured({required this.onSetup});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.settings_remote, size: 64),
            const SizedBox(height: 16),
            const Text('Find your receiver to get started.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onSetup, child: const Text('Set up')),
          ]),
        ),
      );
}
