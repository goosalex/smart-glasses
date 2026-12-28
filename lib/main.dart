import 'dart:io';

import 'package:flutter/material.dart';

import 'demo.dart';
import 'lyrics/lrclib.dart';
import 'native.dart' as native;
import 'player/player.dart';
import 'session.dart';
import 'store.dart';
import 'ui/lyrics_screen.dart';

const _demo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final folder = await native.storageDirectory();
  final store = Store(File('$folder/${_demo ? 'demo-songs' : 'songs'}.json'));
  await store.load();
  final session = LyricsSession(
    player: _demo ? demoPlayer() : AppleMusicPlayer(),
    lrclib: _demo ? demoLyrics() : Lrclib(),
    store: store,
    romanize: native.romanize,
  );
  runApp(HaloLyricsApp(session: session));
}

class HaloLyricsApp extends StatefulWidget {
  const HaloLyricsApp({super.key, required this.session});
  final LyricsSession session;

  @override
  State<HaloLyricsApp> createState() => _HaloLyricsAppState();
}

class _HaloLyricsAppState extends State<HaloLyricsApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session.start();
    native.keepScreenOn(true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.session.resume();
    if (state == AppLifecycleState.paused) widget.session.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Halo Lyrics',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.amber, brightness: Brightness.dark),
          scaffoldBackgroundColor: Colors.black,
        ),
        home: LyricsScreen(session: widget.session),
      );
}
