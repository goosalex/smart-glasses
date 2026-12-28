import 'dart:convert';

import 'lyrics/lrclib.dart';
import 'player/player.dart';

// Run with --dart-define=DEMO=true. The words are made up for this app.
DemoPlayer demoPlayer() => DemoPlayer(title: 'Demo Song', artist: 'Halo Lyrics', duration: 40);

Lrclib demoLyrics() => Lrclib(
      fetch: (_) async => jsonEncode([
        {
          'id': 1,
          'trackName': 'Demo Song',
          'artistName': 'Halo Lyrics',
          'albumName': 'Made up for testing',
          'duration': 40,
          'syncedLyrics': '''
[00:02.00]This is the first test line
[00:05.00]The second one is right on time
[00:09.00]
[00:12.00]Here is a longer line, to check how the screen wraps words
[00:17.00]Nudge me early, nudge me late
[00:21.00]Hold a line to set it straight
[00:26.00]Almost at the end of it
[00:31.00]Now the demo starts again''',
        },
      ]),
    );
