import 'package:eiscp/eiscp.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../spotify.dart';
import 'spotify_card.dart';
import 'widgets.dart';

/// Now playing + transport for NET (internet radio, DLNA) and USB.
class MediaPage extends StatelessWidget {
  final ReceiverController c;
  final SpotifyService? spotify;
  const MediaPage({super.key, required this.c, this.spotify});

  @override
  Widget build(BuildContext context) {
    final s = c.state;
    final ok = c.connected && s.power == true;
    final t = Theme.of(context).textTheme;
    final playing = s.playStatus == 'P';
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (spotify != null) SpotifyCard(spotify: spotify!, c: c),
        SectionCard(
          title: 'Receiver NET / USB',
          child: Column(children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: '2B', label: Text('NET')),
                ButtonSegment(value: '29', label: Text('USB')),
              ],
              selected: {if (s.input == '2B' || s.input == '29') s.input!},
              emptySelectionAllowed: true,
              onSelectionChanged: c.connected ? (v) => c.selectInput(v.first) : null,
            ),
            const SizedBox(height: 24),
            const Icon(Icons.album, size: 96),
            const SizedBox(height: 16),
            Text(s.isNetwork ? (s.title?.isNotEmpty == true ? s.title! : 'Nothing playing') : 'Select NET or USB',
                style: t.titleLarge, textAlign: TextAlign.center),
            if (s.isNetwork && (s.artist?.isNotEmpty ?? false))
              Text(s.artist!, style: t.titleMedium, textAlign: TextAlign.center),
            if (s.isNetwork && (s.album?.isNotEmpty ?? false))
              Text(s.album!, style: t.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                iconSize: 36,
                onPressed: ok && s.isNetwork ? () => c.send(Cmd.previous) : null,
                icon: const Icon(Icons.skip_previous),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                iconSize: 48,
                onPressed: ok && s.isNetwork ? () => c.send(playing ? Cmd.pause : Cmd.play) : null,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              ),
              const SizedBox(width: 8),
              IconButton(
                iconSize: 36,
                onPressed: ok && s.isNetwork ? () => c.send(Cmd.stop) : null,
                icon: const Icon(Icons.stop),
              ),
              const SizedBox(width: 8),
              IconButton(
                iconSize: 36,
                onPressed: ok && s.isNetwork ? () => c.send(Cmd.next) : null,
                icon: const Icon(Icons.skip_next),
              ),
            ]),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Browse stations and folders on the receiver\'s own screen; '
            'these buttons control what is playing.',
            style: TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
