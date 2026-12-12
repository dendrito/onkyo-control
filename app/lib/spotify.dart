import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Spotify Web API: now playing, play/pause/skip, and moving playback to the
/// ESP32 Spotify player. Uses the PKCE flow, so no client secret is stored.
///
/// The Spotify app (developer dashboard) must list [redirectUri] under
/// Redirect URIs. Override the client ID at build time with
/// --dart-define=SPOTIFY_CLIENT_ID=...
class SpotifyService extends ChangeNotifier {
  static const clientId =
      String.fromEnvironment('SPOTIFY_CLIENT_ID', defaultValue: '3949e2cc4f5e4afba699d9cb5c560d12');
  static const redirectUri = 'onkyocontrol://spotify-auth';
  static const _scopes =
      'user-read-playback-state user-modify-playback-state user-read-currently-playing';
  static const _refreshKey = 'spotify.refresh';
  static const _deviceKey = 'spotify.device';

  /// Sign-in needs a custom URL scheme, which browsers don't have.
  static bool get supported => !kIsWeb && clientId.isNotEmpty;

  final http.Client _http;
  SpotifyService({http.Client? client}) : _http = client ?? http.Client();

  String? _token;
  DateTime _expires = DateTime(0);
  String? _refresh;
  bool get signedIn => _refresh != null;

  /// Name of the ESP32 player as it appears in Spotify (e.g. "Sala").
  String playerName = '';

  SpotifyNowPlaying? now;
  String? error;
  Timer? _poll;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _refresh = p.getString(_refreshKey);
    playerName = p.getString(_deviceKey) ?? '';
    notifyListeners();
  }

  Future<void> setPlayerName(String name) async {
    playerName = name.trim();
    final p = await SharedPreferences.getInstance();
    await p.setString(_deviceKey, playerName);
    notifyListeners();
  }

  // ---- Auth ----

  static String _random(int n) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(n, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> signIn() async {
    error = null;
    final verifier = _random(64);
    final challenge =
        base64UrlEncode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');
    final state = _random(16);
    final url = Uri.https('accounts.spotify.com', '/authorize', {
      'client_id': clientId,
      'response_type': 'code',
      'redirect_uri': redirectUri,
      'code_challenge_method': 'S256',
      'code_challenge': challenge,
      'scope': _scopes,
      'state': state,
    });
    try {
      final result = await FlutterWebAuth2.authenticate(
          url: url.toString(), callbackUrlScheme: 'onkyocontrol');
      final q = Uri.parse(result).queryParameters;
      if (q['error'] != null) throw Exception(q['error']);
      if (q['state'] != state || q['code'] == null) throw Exception('Sign-in was interrupted');
      await _exchange({
        'grant_type': 'authorization_code',
        'code': q['code']!,
        'redirect_uri': redirectUri,
        'code_verifier': verifier,
      });
      startPolling();
    } catch (e) {
      error = 'Spotify sign-in failed: $e';
    }
    notifyListeners();
  }

  Future<void> signOut() async {
    _refresh = null;
    _token = null;
    now = null;
    stopPolling();
    final p = await SharedPreferences.getInstance();
    await p.remove(_refreshKey);
    notifyListeners();
  }

  Future<void> _exchange(Map<String, String> body) async {
    final r = await _http
        .post(Uri.https('accounts.spotify.com', '/api/token'),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {...body, 'client_id': clientId})
        .timeout(const Duration(seconds: 15));
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) {
      if (j['error'] == 'invalid_grant') await signOut();
      throw Exception(j['error_description'] ?? j['error'] ?? r.statusCode);
    }
    _token = j['access_token'] as String;
    _expires = DateTime.now().add(Duration(seconds: (j['expires_in'] as num).toInt() - 60));
    final refresh = j['refresh_token'] as String?;
    if (refresh != null) {
      _refresh = refresh;
      final p = await SharedPreferences.getInstance();
      await p.setString(_refreshKey, refresh);
    }
  }

  Future<String> _accessToken() async {
    if (_token != null && DateTime.now().isBefore(_expires)) return _token!;
    if (_refresh == null) throw Exception('Not signed in to Spotify');
    await _exchange({'grant_type': 'refresh_token', 'refresh_token': _refresh!});
    return _token!;
  }

  Future<http.Response> _api(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    final uri = Uri.https('api.spotify.com', '/v1$path', query);
    final headers = {
      'Authorization': 'Bearer ${await _accessToken()}',
      'Content-Type': 'application/json',
    };
    final req = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) req.body = jsonEncode(body);
    return http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 10)));
  }

  // ---- Player ----

  void startPolling() {
    if (!signedIn) return;
    _poll?.cancel();
    refresh();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => refresh());
  }

  void stopPolling() {
    _poll?.cancel();
    _poll = null;
  }

  Future<void> refresh() async {
    if (!signedIn) return;
    try {
      final r = await _api('GET', '/me/player');
      now = r.statusCode == 204 || r.body.isEmpty
          ? null
          : SpotifyNowPlaying.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
      error = null;
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  Future<void> _command(String method, String path, {Object? body}) async {
    try {
      final r = await _api(method, path, body: body);
      if (r.statusCode >= 300) {
        String? msg;
        if (r.body.isNotEmpty) {
          final j = jsonDecode(r.body);
          final e = j is Map ? j['error'] : null;
          if (e is Map) msg = e['message'] as String?;
        }
        error = msg ?? 'Spotify error ${r.statusCode}';
      } else {
        error = null;
      }
    } catch (e) {
      error = '$e';
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await refresh();
  }

  Future<void> playPause() =>
      _command('PUT', now?.isPlaying == true ? '/me/player/pause' : '/me/player/play');
  Future<void> next() => _command('POST', '/me/player/next');
  Future<void> previous() => _command('POST', '/me/player/previous');

  /// Moves playback to the ESP32 player (by name) and starts playing.
  Future<bool> playOnPlayer() async {
    try {
      final r = await _api('GET', '/me/player/devices');
      final devices = (jsonDecode(r.body)['devices'] as List).cast<Map<String, dynamic>>();
      final want = playerName.toLowerCase();
      final d = devices.where((d) =>
          want.isNotEmpty && (d['name'] as String).toLowerCase() == want).firstOrNull;
      if (d == null) {
        error = devices.isEmpty
            ? 'No Spotify devices visible. Open Spotify on your phone once so the player registers.'
            : 'Player "$playerName" not found. Visible: ${devices.map((d) => d['name']).join(', ')}';
        notifyListeners();
        return false;
      }
      await _command('PUT', '/me/player', body: {
        'device_ids': [d['id']],
        'play': true,
      });
      return error == null;
    } catch (e) {
      error = '$e';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}

class SpotifyNowPlaying {
  final bool isPlaying;
  final String? title;
  final String? artist;
  final String? album;
  final String? imageUrl;
  final String? deviceName;
  final int progressMs;
  final int durationMs;

  SpotifyNowPlaying({
    required this.isPlaying,
    this.title,
    this.artist,
    this.album,
    this.imageUrl,
    this.deviceName,
    this.progressMs = 0,
    this.durationMs = 0,
  });

  factory SpotifyNowPlaying.fromJson(Map<String, dynamic> j) {
    final item = j['item'] as Map<String, dynamic>?;
    final images = (item?['album']?['images'] as List?) ?? (item?['images'] as List?) ?? const [];
    final artists = (item?['artists'] as List?)?.map((a) => a['name']).join(', ') ??
        item?['show']?['name'] as String?;
    return SpotifyNowPlaying(
      isPlaying: j['is_playing'] == true,
      title: item?['name'] as String?,
      artist: artists,
      album: item?['album']?['name'] as String?,
      imageUrl: images.isNotEmpty ? images.first['url'] as String? : null,
      deviceName: j['device']?['name'] as String?,
      progressMs: (j['progress_ms'] as num?)?.toInt() ?? 0,
      durationMs: (item?['duration_ms'] as num?)?.toInt() ?? 0,
    );
  }
}
