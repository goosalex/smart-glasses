import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halo_lyrics/lyrics/lrclib.dart';
import 'package:halo_lyrics/player/player.dart';
import 'package:halo_lyrics/session.dart';
import 'package:halo_lyrics/store.dart';
import 'package:halo_lyrics/ui/lyrics_screen.dart';

class FakePlayer implements Player {
  PlayerState? state;
  @override
  Future<bool> authorize() async => true;
  @override
  Future<PlayerState?> read() async => state;
}

/// Keeps everything in memory, because widget tests cannot wait for real files.
class MemoryStore extends Store {
  MemoryStore() : super(File('unused'));
  @override
  Future<void> save() async {}
}

PlayerState playing(String title, int atMs) => PlayerState(
    title: title, artist: 'Band', album: '', duration: 100, position: Duration(milliseconds: atMs), playing: true);

String answer(String title, String lrc, {double duration = 100}) => jsonEncode([
      {'id': title.hashCode, 'trackName': title, 'artistName': 'Band', 'duration': duration, 'syncedLyrics': lrc},
    ]);

void main() {
  late FakePlayer player;
  late Future<String> Function(Uri) fetch;
  late LyricsSession session;
  final romanizeModes = <String>[];

  setUp(() {
    player = FakePlayer();
    romanizeModes.clear();
    fetch = (uri) async =>
        answer(uri.queryParameters['track_name'] ?? 'Found', '[00:01.00]one\n[00:02.00]two\n[00:03.00]three');
    session = LyricsSession(
      player: player,
      lrclib: Lrclib(fetch: (uri) => fetch(uri)),
      store: MemoryStore(),
      romanize: (lines, mode) async {
        romanizeModes.add(mode);
        return [for (final _ in lines) 'latin'];
      },
      now: () => Duration.zero,
    );
  });

  Future<void> poll() async {
    await session.poll();
    await pumpEventQueue();
  }

  test('follows the song, and a nudge moves the lyrics', () async {
    player.state = playing('A', 2100);
    await poll();
    expect(session.status, LyricsStatus.ready);
    expect(session.lines[session.current].text, 'two');
    session.nudge(const Duration(milliseconds: 250));
    expect(session.lines[session.current].text, 'one', reason: 'later means the line has not come yet');
    session.syncTo(2);
    expect(session.lines[session.current].text, 'three');
  });

  test('keeps the timing of each song separately', () async {
    player.state = playing('A', 0);
    await poll();
    session.nudge(const Duration(seconds: 1));
    player.state = playing('B', 0);
    await poll();
    expect(session.shift, Duration.zero);
    player.state = playing('A', 0);
    await poll();
    expect(session.shift, const Duration(seconds: 1));
  });

  test('ignores a late answer for a skipped song', () async {
    final slow = Completer<String>();
    final normal = fetch;
    fetch = (uri) => uri.queryParameters['track_name'] == 'A' ? slow.future : normal(uri);
    player.state = playing('A', 0);
    await poll();
    player.state = playing('B', 0);
    await poll();
    slow.complete(answer('A', '[00:01.00]wrong song'));
    await pumpEventQueue();
    expect(session.version!.title, 'B');
  });

  test('romanizes Japanese but leaves Arabic alone', () async {
    fetch = (uri) async => answer('A', '[00:01.00]これはテスト');
    player.state = playing('A', 0);
    await poll();
    expect(romanizeModes, ['japanese']);
    expect(session.lines.single.text, 'latin');
    fetch = (uri) async => answer('B', '[00:01.00]مرحبا');
    player.state = playing('B', 0);
    await poll();
    expect(romanizeModes, ['japanese']);
    expect(session.lines.single.text, 'مرحبا');
  });

  test('reports a network failure separately from missing lyrics', () async {
    fetch = (_) async => throw const LrclibException('Could not reach LRCLIB');
    player.state = playing('A', 0);
    await poll();
    expect(session.status, LyricsStatus.failed);
    fetch = (_) async => '[]';
    await session.loadLyrics();
    expect(session.status, LyricsStatus.missing);
  });

  test('saves songs across launches and survives a damaged file', () async {
    final folder = await Directory.systemTemp.createTemp('halo_lyrics_test');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/songs.json');
    final store = Store(file);
    await store.load();
    store.song('k').shift = const Duration(milliseconds: 750);
    store.song('k').version = LyricsVersion(
        id: 1, title: 'A', artist: 'B', album: '', duration: 9, synced: '[00:01.00]x');
    await Future.wait([store.save(), store.save()]);
    final again = Store(file);
    await again.load();
    expect(again.song('k').shift, const Duration(milliseconds: 750));
    expect(again.song('k').version!.synced, '[00:01.00]x');
    await file.writeAsString('{broken');
    final damaged = Store(file);
    await damaged.load();
    expect(damaged.song('k').version, isNull);
    expect(File('${file.path}.broken').existsSync(), isTrue);
  });

  testWidgets('screen: nudge, hold a line, and pick lyrics by hand', (tester) async {
    player.state = playing('A', 1500);
    await session.poll();
    await tester.pumpWidget(MaterialApp(home: LyricsScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('On time'), findsOneWidget);
    await tester.tap(find.text('Earlier'));
    await tester.pump();
    expect(find.text('0.25 s earlier'), findsOneWidget);
    await tester.longPress(find.text('three'));
    await tester.pump();
    expect(find.text('1.50 s earlier'), findsOneWidget);
    fetch = (uri) async => answer('Original', '[00:01.00]other', duration: 90);
    await tester.tap(find.byTooltip('Choose other lyrics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Original'));
    await tester.pumpAndSettle();
    expect(find.text('other'), findsOneWidget);
    expect(find.textContaining('10 s shorter'), findsOneWidget);
    expect(find.text('On time'), findsOneWidget);
  });
}
