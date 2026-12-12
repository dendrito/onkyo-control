import 'package:eiscp/eiscp.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../net/bridge_transport.dart';
import '../net/platform.dart';
import '../settings.dart';
import '../spotify.dart';

class SettingsPage extends StatefulWidget {
  final Settings settings;
  final ReceiverController controller;
  final SpotifyService? spotify;
  const SettingsPage({super.key, required this.settings, required this.controller, this.spotify});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late ConnectionMode _mode = widget.settings.mode;
  late final _host = TextEditingController(text: widget.settings.host);
  late final _bridge = TextEditingController(text: widget.settings.bridgeUrl);
  late double _cap = widget.settings.volumeCap.toDouble();
  late String? _spotify = widget.settings.spotifyInput;
  late final _playerName = TextEditingController(text: widget.spotify?.playerName ?? '');
  bool _scanning = false;
  List<DiscoveryReply>? _found;
  String? _scanError;

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _scanError = null;
    });
    try {
      final found = _mode == ConnectionMode.direct
          ? await discoverDirect()
          : await BridgeTransport.discover(
              Uri.parse(_bridge.text.contains('://') ? _bridge.text : 'http://${_bridge.text}'));
      setState(() => _found = found);
    } catch (e) {
      setState(() => _scanError = '$e');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _save() async {
    await widget.settings.update(
      mode: _mode,
      host: _host.text,
      bridgeUrl: _bridge.text,
      volumeCap: _cap.round(),
      spotifyInput: _spotify,
      clearSpotify: _spotify == null,
    );
    await widget.spotify?.setPlayerName(_playerName.text);
    widget.controller.connect();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), actions: [
        TextButton(onPressed: _save, child: const Text('Save')),
      ]),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Connection', style: t.titleMedium),
            const SizedBox(height: 8),
            if (supportsDirect)
              SegmentedButton<ConnectionMode>(
                segments: const [
                  ButtonSegment(value: ConnectionMode.direct, label: Text('Direct'), icon: Icon(Icons.wifi)),
                  ButtonSegment(value: ConnectionMode.bridge, label: Text('Via bridge'), icon: Icon(Icons.hub_outlined)),
                ],
                selected: {_mode},
                onSelectionChanged: (v) => setState(() {
                  _mode = v.first;
                  _found = null;
                }),
              )
            else
              const Text('In a browser the app reaches the receiver through the bridge '
                  '(the ESP32 or computer that served this page).'),
            const SizedBox(height: 16),
            if (_mode == ConnectionMode.bridge) ...[
              TextField(
                controller: _bridge,
                decoration: const InputDecoration(
                  labelText: 'Bridge address',
                  hintText: 'http://onkyo-bridge.local',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _host,
              decoration: InputDecoration(
                labelText: _mode == ConnectionMode.direct
                    ? 'Receiver IP address'
                    : 'Receiver IP (optional, bridge finds it otherwise)',
                hintText: '192.168.1.50',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _scanning ? null : _scan,
              icon: _scanning
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.search),
              label: const Text('Find receivers on my network'),
            ),
            if (_scanError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_scanError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (_found != null && _found!.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('No receiver answered. Make sure it is on the same Wi-Fi/network, '
                    'and that Network Standby is on in its setup menu.'),
              ),
            for (final r in _found ?? const <DiscoveryReply>[])
              ListTile(
                leading: const Icon(Icons.speaker_group_outlined),
                title: Text(r.model),
                subtitle: Text(r.host),
                trailing: _host.text == r.host ? const Icon(Icons.check) : null,
                onTap: () => setState(() => _host.text = r.host),
              ),
            const Divider(height: 32),
            Text('Volume limit: ${_cap.round()}', style: t.titleMedium),
            const Text('The app never sets the volume above this.'),
            Slider(value: _cap, min: 20, max: 100, divisions: 80, onChanged: (v) => setState(() => _cap = v)),
            const Divider(height: 32),
            Text('Spotify button', style: t.titleMedium),
            const Text('Which input your Spotify player (ESP32) is plugged into. '
                'Adds a one-tap Spotify button that powers on and switches to it.'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: _spotify,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem(value: null, child: Text('None')),
                for (final i in inputs) DropdownMenuItem(value: i.code, child: Text(i.label)),
              ],
              onChanged: (v) => setState(() => _spotify = v),
            ),
            if (widget.spotify != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _playerName,
                decoration: const InputDecoration(
                  labelText: 'Spotify player name',
                  hintText: 'Sala (as shown in the Spotify app)',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.spotify!.signedIn)
                TextButton(onPressed: widget.spotify!.signOut, child: const Text('Sign out of Spotify')),
            ],
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Save and connect')),
          ]),
        ),
      ),
    );
  }
}
