# Halo Lyrics

A personal sing-along app. It follows the song playing in the iPhone's Music app and shows
time-synced lyrics, on the phone for now and on Brilliant Labs Halo glasses later.

## Run it

On an iPhone (the Simulator has no Music app):

    flutter run --release

In the Simulator, with a made-up song:

    flutter run --dart-define=DEMO=true

## Use it

- **Earlier / Later** moves the lyrics by a quarter of a second. Tap the value in the middle to reset it.
- **Hold a line** at the moment it is sung to line everything up at once.
- **The search button** picks other lyrics, for example the original song's lyrics for a cover.

Lyrics and timing are remembered per song.

## How it works

- `ios/Runner/NativeBridge.swift` reads the track and position from the Music app.
- `ios/Runner/Romanizer.swift` turns Japanese, Chinese, Hindi and other scripts into Latin letters.
  Arabic and Hebrew stay as they are, because they leave out most vowels.
- `lib/lyrics/lrclib.dart` gets lyrics from [LRCLIB](https://lrclib.net) and picks the version whose
  length matches, preferring Latin letters. Only song and artist names are sent.
- `lib/session.dart` works out the current line. The glasses display will listen to it too.

## Check it

    flutter analyze && flutter test
    dart run tool/check_songs.dart "Thunder / Imagine Dragons"

The romanizer tests are the `RunnerTests` target in `ios/Runner.xcworkspace`.

## Plan

1. Apple Music mode on the phone (built, still to be tried on a real iPhone).
2. Current and next line on the Halo. First check whether iOS suspends the app when the phone locks.
3. Radio mode with ShazamKit, using the iPhone microphone and then the Halo's.
