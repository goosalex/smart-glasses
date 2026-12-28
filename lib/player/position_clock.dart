/// Estimates the song position between polls of the music player.
///
/// Small disagreements with the player are blended in, so jitter does not make
/// lyrics flicker between two lines. Seeks and pauses apply at once.
class PositionClock {
  PositionClock(this._now);

  final Duration Function() _now;
  Duration _base = Duration.zero;
  Duration _at = Duration.zero;
  bool _playing = false;

  static const _jump = Duration(milliseconds: 350);

  Duration get position => _playing ? _base + (_now() - _at) : _base;

  void update(Duration reported, {required bool playing, bool reset = false}) {
    final drift = reported - position;
    final smooth = !reset && playing && _playing && drift.abs() < _jump;
    _base = smooth ? position + drift * 0.2 : reported;
    _at = _now();
    _playing = playing;
  }
}
