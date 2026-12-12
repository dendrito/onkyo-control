import 'package:flutter_test/flutter_test.dart';
import 'package:onkyo_control/spotify.dart';

void main() {
  test('parses the player state', () {
    final n = SpotifyNowPlaying.fromJson({
      'is_playing': true,
      'progress_ms': 30000,
      'device': {'name': 'Sala'},
      'item': {
        'name': 'Garota de Ipanema',
        'duration_ms': 180000,
        'artists': [{'name': 'Tom Jobim'}, {'name': 'Vinicius'}],
        'album': {'name': 'Album', 'images': [{'url': 'https://i.scdn.co/x'}]},
      },
    });
    expect(n.isPlaying, isTrue);
    expect(n.title, 'Garota de Ipanema');
    expect(n.artist, 'Tom Jobim, Vinicius');
    expect(n.deviceName, 'Sala');
    expect(n.imageUrl, 'https://i.scdn.co/x');
  });
}
