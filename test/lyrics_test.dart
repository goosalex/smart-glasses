import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:halo_lyrics/lyrics/lrc.dart';
import 'package:halo_lyrics/lyrics/lrclib.dart';
import 'package:halo_lyrics/lyrics/script.dart';
import 'package:halo_lyrics/player/position_clock.dart';

Duration ms(int n) => Duration(milliseconds: n);

LyricsVersion version(int id, double duration, {String text = 'test words', String title = 'Song'}) =>
    LyricsVersion(
        id: id, title: title, artist: 'Band', album: '', duration: duration, synced: '[00:01.00]$text');

void main() {
  group('LRC', () {
    test('reads times, repeated lines, breaks and headers', () {
      final lines = parseLrc('[ar:Band]\r\n[00:10.5]second\n[00:01.25][01:02.003]chorus\n[00:12]\nno time');
      expect(lines.map((l) => (l.start.inMilliseconds, l.text)),
          [(1250, 'chorus'), (10500, 'second'), (12000, ''), (62003, 'chorus')]);
    });

    test('applies the offset header and drops word times', () {
      final lines = parseLrc('[offset:500]\n[00:02.00]<00:02.00>one <00:02.50>two');
      expect(lines.single.start, ms(1500));
      expect(lines.single.text, 'one two');
    });

    test('finds the line at a position', () {
      final lines = parseLrc('[00:01.00]a\n[00:02.00]b');
      expect([0, 999, 1000, 1999, 2000, 9000].map((p) => lineIndexAt(lines, ms(p))), [-1, -1, 0, 0, 1, 1]);
      expect(lineIndexAt([], ms(5)), -1);
    });
  });

  group('ranking', () {
    test('prefers Latin letters within the same recording', () {
      final ranked = rankVersions([version(1, 321, text: 'नमस्ते'), version(2, 323)], 321);
      expect(ranked.first.id, 2);
    });

    test('prefers the right recording over Latin letters', () {
      final ranked = rankVersions([version(1, 321, text: 'नमस्ते'), version(2, 286)], 321);
      expect(ranked.first.id, 1);
    });

    test('drops versions without synced lyrics', () {
      final empty = LyricsVersion(id: 1, title: '', artist: '', album: '', duration: 1, synced: '');
      expect(rankVersions([empty], 1), isEmpty);
    });
  });

  test('simplifies store titles and artists', () {
    expect(cleanTitle('Song (feat. X) [Remastered]'), 'Song');
    expect(cleanTitle('Song - Live 2010'), 'Song');
    expect(cleanTitle('(Everything)'), '(Everything)');
    expect(primaryArtist('A Band, B & C'), 'A Band');
    expect(primaryArtist('A Band feat. B'), 'A Band');
    expect(primaryArtist('Swift'), 'Swift');
    expect(normalize("Non C'è"), 'nonce');
  });

  test('recognizes scripts per song', () {
    expect(scriptOf('hello'), Script.latin);
    expect(scriptOf('مرحبا بك'), Script.arabic);
    expect(scriptOf('東京 です'), Script.japanese);
    expect(scriptOf('你好世界'), Script.chinese);
    expect(scriptOf('नमस्ते'), Script.other);
    expect(scriptOf('1 2 3'), Script.latin);
    expect(canRomanize(Script.arabic), isFalse);
    expect(canRomanize(Script.other), isTrue);
  });

  test('search retries with simplified names and rejects other songs', () async {
    final asked = <String>[];
    final api = Lrclib(fetch: (uri) async {
      asked.add(uri.queryParameters['track_name']!);
      return jsonEncode([
        if (asked.last == 'Song') version(7, 100).toJson(),
        version(8, 100, title: 'Unrelated').toJson(),
      ]);
    });
    final found = await api.find('Song (Remastered)', 'Band', 100);
    expect(found.map((v) => v.id), [7]);
    expect(asked, ['Song (Remastered)', 'Song']);
  });

  group('clock', () {
    test('runs while playing, stops when paused, jumps on seek', () {
      var now = Duration.zero;
      final clock = PositionClock(() => now)..update(ms(1000), playing: true);
      now = ms(400);
      expect(clock.position, ms(1400));
      clock.update(ms(9000), playing: true);
      expect(clock.position, ms(9000));
      clock.update(ms(9100), playing: false);
      now = ms(5000);
      expect(clock.position, ms(9100));
    });

    test('smooths small jitter', () {
      var now = Duration.zero;
      final clock = PositionClock(() => now)..update(ms(1000), playing: true);
      now = ms(500);
      clock.update(ms(1400), playing: true);
      expect(clock.position, ms(1480));
    });
  });
}
