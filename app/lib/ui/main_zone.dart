import 'package:eiscp/eiscp.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import 'widgets.dart';

class MainZonePage extends StatelessWidget {
  final ReceiverController c;
  const MainZonePage({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final s = c.state;
    final ok = c.connected;
    final on = s.power == true;
    final spotify = c.settings.spotifyInput;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SectionCard(
          child: VolumeControl(
            power: s.power,
            volume: s.volume,
            muted: s.muted,
            cap: c.settings.volumeCap,
            enabled: ok,
            onPower: c.setPower,
            onVolume: c.setVolume,
            onMute: c.toggleMute,
            onUp: c.volumeUp,
            onDown: c.volumeDown,
          ),
        ),
        if (spotify != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1DB954),
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: ok ? c.playSpotify : null,
              icon: const Icon(Icons.graphic_eq),
              label: Text('Spotify  ·  ${labelFor(inputs, spotify)}'),
            ),
          ),
        SectionCard(
          title: 'Input',
          trailing: Text(s.inputLabel, style: Theme.of(context).textTheme.labelLarge),
          child: ChoiceGrid(
            choices: inputs,
            selected: s.input,
            enabled: ok,
            onSelect: c.selectInput,
          ),
        ),
        SectionCard(
          title: 'Listening mode',
          trailing: Text(s.modeLabel, style: Theme.of(context).textTheme.labelLarge),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              for (final (label, cmd, icon) in const [
                ('Movie', Cmd.modeMovie, Icons.movie_outlined),
                ('Music', Cmd.modeMusic, Icons.music_note_outlined),
                ('Game', Cmd.modeGame, Icons.sports_esports_outlined),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: OutlinedButton.icon(
                      onPressed: ok && on ? () => c.send(cmd) : null,
                      icon: Icon(icon),
                      label: Text(label),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            ChoiceGrid(
              choices: listeningModes,
              selected: s.listeningMode,
              enabled: ok && on,
              onSelect: c.selectMode,
            ),
          ]),
        ),
      ],
    );
  }
}
