import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import '../spotify.dart';
import 'widgets.dart';

/// Spotify now playing + controls, and "Play here" which moves playback to
/// the ESP32 player and switches the receiver to its input.
class SpotifyCard extends StatefulWidget {
  final SpotifyService spotify;
  final ReceiverController c;
  const SpotifyCard({super.key, required this.spotify, required this.c});

  @override
  State<SpotifyCard> createState() => _SpotifyCardState();
}

class _SpotifyCardState extends State<SpotifyCard> {
  @override
  void initState() {
    super.initState();
    widget.spotify.startPolling();
  }

  @override
  void dispose() {
    widget.spotify.stopPolling();
    super.dispose();
  }

  Future<void> _playHere() async {
    widget.c.playSpotify(); // power on + switch input
    await widget.spotify.playOnPlayer();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.spotify;
    final t = Theme.of(context).textTheme;
    const green = Color(0xFF1DB954);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        if (!s.signedIn) {
          return SectionCard(
            title: 'Spotify',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Sign in to see what\'s playing and control it from here.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: green, foregroundColor: Colors.black),
                onPressed: s.signIn,
                icon: const Icon(Icons.login),
                label: const Text('Sign in with Spotify'),
              ),
              if (s.error != null) ...[
                const SizedBox(height: 8),
                Text(s.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ]),
          );
        }
        final n = s.now;
        final onPlayer = n?.deviceName != null &&
            s.playerName.isNotEmpty &&
            n!.deviceName!.toLowerCase() == s.playerName.toLowerCase();
        return SectionCard(
          title: 'Spotify',
          trailing: n?.deviceName == null
              ? null
              : Chip(
                  avatar: Icon(Icons.speaker, size: 16, color: onPlayer ? green : null),
                  label: Text(n!.deviceName!),
                ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: n?.imageUrl == null
                      ? const ColoredBox(color: Colors.black12, child: Icon(Icons.music_note, size: 40))
                      : Image.network(n!.imageUrl!, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n?.title ?? 'Nothing playing', style: t.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (n?.artist != null) Text(n!.artist!, style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (n?.album != null) Text(n!.album!, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ]),
            if (n != null && n.durationMs > 0) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: (n.progressMs / n.durationMs).clamp(0, 1)),
            ],
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(iconSize: 32, onPressed: n == null ? null : s.previous, icon: const Icon(Icons.skip_previous)),
              IconButton.filled(
                iconSize: 40,
                onPressed: n == null ? null : s.playPause,
                icon: Icon(n?.isPlaying == true ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(iconSize: 32, onPressed: n == null ? null : s.next, icon: const Icon(Icons.skip_next)),
            ]),
            if (!onPlayer)
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: green, foregroundColor: Colors.black),
                onPressed: s.playerName.isEmpty ? null : _playHere,
                icon: const Icon(Icons.speaker_group),
                label: Text(s.playerName.isEmpty
                    ? 'Set the player name in Settings'
                    : 'Play on ${s.playerName}'),
              ),
            if (s.error != null) ...[
              const SizedBox(height: 8),
              Text(s.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ]),
        );
      },
    );
  }
}
