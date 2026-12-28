import 'package:flutter/services.dart';

/// What the music player is doing at one moment.
class PlayerState {
  const PlayerState({
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.position,
    required this.playing,
  });

  final String title, artist, album;
  final double duration;
  final Duration position;
  final bool playing;

  /// Identifies the recording, for saved timing and lyrics choices.
  String get key => '$title\n$artist\n${duration.round()}';
}

abstract class Player {
  /// True once the app may read the Music app.
  Future<bool> authorize();

  /// Null when nothing is loaded.
  Future<PlayerState?> read();
}

/// The iPhone's own Music app.
class AppleMusicPlayer implements Player {
  static const _channel = MethodChannel('halo_lyrics/native');

  @override
  Future<bool> authorize() async => await _channel.invokeMethod<bool>('authorize') ?? false;

  @override
  Future<PlayerState?> read() async {
    final m = await _channel.invokeMapMethod<String, Object?>('nowPlaying');
    if (m == null) return null;
    return PlayerState(
      title: m['title']! as String,
      artist: m['artist']! as String,
      album: m['album']! as String,
      duration: (m['duration']! as num).toDouble(),
      position: Duration(milliseconds: ((m['position']! as num) * 1000).round()),
      playing: m['playing']! as bool,
    );
  }
}

/// Pretends to play a song, because the iOS Simulator has no Music app.
class DemoPlayer implements Player {
  DemoPlayer({required this.title, required this.artist, required this.duration});

  final String title, artist;
  final double duration;
  final _watch = Stopwatch()..start();

  @override
  Future<bool> authorize() async => true;

  @override
  Future<PlayerState?> read() async => PlayerState(
        title: title,
        artist: artist,
        album: '',
        duration: duration,
        position: Duration(milliseconds: _watch.elapsedMilliseconds % (duration * 1000).round()),
        playing: true,
      );
}
