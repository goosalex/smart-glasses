import 'dart:async';

import 'package:flutter/foundation.dart';

import 'lyrics/lrc.dart';
import 'lyrics/lrclib.dart';
import 'lyrics/script.dart';
import 'player/player.dart';
import 'player/position_clock.dart';
import 'store.dart';

enum LyricsStatus { idle, loading, ready, missing, failed }

/// Follows the player and works out which lyric line is being sung.
/// The phone screen shows this today; the glasses can listen to it later.
class LyricsSession extends ChangeNotifier {
  LyricsSession({
    required this.player,
    required this.lrclib,
    required this.store,
    required this.romanize,
    Duration Function()? now,
  }) {
    final watch = Stopwatch()..start();
    _clock = PositionClock(now ?? () => watch.elapsed);
  }

  final Player player;
  final Lrclib lrclib;
  final Store store;
  final Future<List<String>> Function(List<String> lines, String mode) romanize;

  late final PositionClock _clock;
  Timer? _pollTimer, _tickTimer;
  bool _polling = false;
  int _request = 0;

  bool authorized = true;
  PlayerState? track;
  LyricsStatus status = LyricsStatus.idle;
  String error = '';
  LyricsVersion? version;
  List<LyricsVersion> versions = const [];
  List<LyricLine> lines = const [];
  bool romanized = false;
  int current = -1;

  Duration get shift => track == null ? Duration.zero : store.song(track!.key).shift;

  /// Seconds between the lyrics' recording and the track, when that matters.
  double? get lengthMismatch {
    final t = track, v = version;
    if (t == null || v == null || t.duration <= 0) return null;
    final gap = v.duration - t.duration;
    return gap.abs() > sameRecordingSeconds ? gap : null;
  }

  Future<void> start() async {
    authorized = await player.authorize();
    notifyListeners();
    if (!authorized) return;
    resume();
  }

  void resume() {
    if (!authorized) return;
    pause();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => poll());
    _tickTimer = Timer.periodic(const Duration(milliseconds: 50), (_) => tick());
    unawaited(poll());
  }

  void pause() {
    _pollTimer?.cancel();
    _tickTimer?.cancel();
  }

  Future<void> poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final next = await player.read();
      final changed = next?.key != track?.key;
      final toggled = next?.playing != track?.playing;
      track = next;
      if (next != null) _clock.update(next.position, playing: next.playing, reset: changed);
      if (changed) {
        unawaited(loadLyrics());
      } else if (toggled) {
        notifyListeners();
      }
      tick();
    } finally {
      _polling = false;
    }
  }

  void tick() {
    // A positive shift means the lyrics come later.
    final index = lineIndexAt(lines, _clock.position - shift);
    if (index != current) {
      current = index;
      notifyListeners();
    }
  }

  Future<void> loadLyrics() async {
    final request = ++_request;
    final t = track;
    versions = const [];
    _clear();
    if (t == null) {
      status = LyricsStatus.idle;
      notifyListeners();
      return;
    }
    final saved = store.song(t.key).version;
    if (saved != null) return _show(saved, request);
    status = LyricsStatus.loading;
    notifyListeners();
    try {
      final found = await lrclib.find(t.title, t.artist, t.duration);
      if (request != _request) return;
      versions = found;
      if (found.isEmpty) {
        status = LyricsStatus.missing;
        notifyListeners();
      } else {
        store.song(t.key).version = found.first;
        await _show(found.first, request);
        unawaited(store.save());
      }
    } on LrclibException catch (e) {
      if (request != _request) return;
      status = LyricsStatus.failed;
      error = e.message;
      notifyListeners();
    }
  }

  void _clear() {
    version = null;
    lines = const [];
    romanized = false;
    current = -1;
  }

  Future<void> _show(LyricsVersion v, int request) async {
    var parsed = parseLrc(v.synced);
    var converted = false;
    if (canRomanize(v.script)) {
      try {
        final texts = await romanize([for (final l in parsed) l.text], romanizerMode(v.script));
        if (texts.length == parsed.length) {
          parsed = [for (var i = 0; i < parsed.length; i++) LyricLine(parsed[i].start, texts[i])];
          converted = true;
        }
      } on Exception catch (e) {
        debugPrint('Romanizing failed, showing the original script: $e');
      }
      if (request != _request) return;
    }
    version = v;
    lines = parsed;
    romanized = converted;
    current = -1;
    status = LyricsStatus.ready;
    tick();
    notifyListeners();
  }

  /// Uses [v] for this song from now on. Its timing starts fresh.
  Future<void> choose(LyricsVersion v) async {
    final t = track;
    if (t == null) return;
    store.song(t.key)
      ..version = v
      ..shift = Duration.zero;
    await _show(v, ++_request);
    unawaited(store.save());
  }

  void nudge(Duration by) => _setShift(shift + by);

  void resetShift() => _setShift(Duration.zero);

  /// Lines up the lyrics so that line [index] is being sung right now.
  void syncTo(int index) => _setShift(_clock.position - lines[index].start);

  void _setShift(Duration value) {
    final t = track;
    if (t == null) return;
    store.song(t.key).shift = value;
    tick();
    notifyListeners();
    unawaited(store.save());
  }

  @override
  void dispose() {
    pause();
    super.dispose();
  }
}
