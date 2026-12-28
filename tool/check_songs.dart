// ignore_for_file: avoid_print
// Runs the app's own lyrics search against real songs.
//   dart run tool/check_songs.dart "Song / Artist" ...
// Looks each one up in Apple's catalogue for its exact names and length.
// Sends only song names, and prints no lyrics.
import 'dart:convert';
import 'dart:io';

import 'package:halo_lyrics/lyrics/lrc.dart';
import 'package:halo_lyrics/lyrics/lrclib.dart';
import 'package:halo_lyrics/lyrics/script.dart';

Future<void> main(List<String> songs) async {
  final client = HttpClient()..userAgent = 'lyrics-app/0.1';
  for (final song in songs) {
    final parts = song.split(' / ');
    var title = parts[0], artist = parts[1];
    var duration = 0.0;
    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': '$title $artist',
      'entity': 'song',
      'limit': '10',
      if (parts.length > 2) 'country': parts[2],
    });
    final response = await (await client.getUrl(uri)).close();
    final results = jsonDecode(await response.transform(utf8.decoder).join())['results'] as List;
    final hit = results.where((r) =>
        normalize(r['trackName'] as String).contains(normalize(title)) &&
        normalize(r['artistName'] as String).contains(normalize(artist))).firstOrNull;
    if (hit != null) {
      title = hit['trackName'] as String;
      artist = hit['artistName'] as String;
      duration = (hit['trackTimeMillis'] as num) / 1000;
    }
    final source = hit == null ? 'not in catalogue' : '${duration.round()} s';
    try {
      final found = await Lrclib().find(title, artist, duration);
      if (found.isEmpty) {
        print('MISSING  $title / $artist ($source)');
      } else {
        final v = found.first;
        final show = canRomanize(v.script) ? 'romanize ${v.script.name}' : v.script.name;
        final fits = duration > 0 && (v.duration - duration).abs() <= sameRecordingSeconds;
        print('${fits ? 'OK      ' : 'CHECK   '} $title / $artist ($source) -> '
            '${v.duration.round()} s, ${parseLrc(v.synced).length} lines, $show');
      }
    } on LrclibException catch (e) {
      print('ERROR    $title / $artist: $e');
    }
  }
  client.close();
}
