import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'script.dart';

/// One version of a song's lyrics on LRCLIB.
class LyricsVersion {
  LyricsVersion({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.synced,
  });

  factory LyricsVersion.fromJson(Map<String, dynamic> j) => LyricsVersion(
        id: j['id'] as int,
        title: j['trackName'] as String? ?? '',
        artist: j['artistName'] as String? ?? '',
        album: j['albumName'] as String? ?? '',
        duration: (j['duration'] as num? ?? 0).toDouble(),
        synced: j['syncedLyrics'] as String? ?? '',
      );

  final int id;
  final String title, artist, album;
  final double duration;
  final String synced;

  late final Script script = scriptOf(synced.replaceAll(RegExp(r'\[[^\]]*\]'), ''));

  Map<String, dynamic> toJson() => {
        'id': id,
        'trackName': title,
        'artistName': artist,
        'albumName': album,
        'duration': duration,
        'syncedLyrics': synced,
      };
}

/// Versions within this many seconds of the track are treated as the same recording.
const sameRecordingSeconds = 3.0;

/// Best first: same recording, then Latin script, then closest length.
/// Script only decides between versions of the same recording, because lyrics
/// timed for another recording are worse than lyrics that need romanizing.
List<LyricsVersion> rankVersions(Iterable<LyricsVersion> versions, double duration) {
  double gap(LyricsVersion v) => duration <= 0 ? 0 : (v.duration - duration).abs();
  final ranked = versions.where((v) => v.synced.trim().isNotEmpty).toList();
  ranked.sort((a, b) {
    final aSame = gap(a) <= sameRecordingSeconds, bSame = gap(b) <= sameRecordingSeconds;
    if (aSame != bSame) return aSame ? -1 : 1;
    if (aSame) {
      final aLatin = a.script == Script.latin, bLatin = b.script == Script.latin;
      if (aLatin != bLatin) return aLatin ? -1 : 1;
    }
    final byGap = gap(a).compareTo(gap(b));
    return byGap != 0 ? byGap : a.id.compareTo(b.id);
  });
  return ranked;
}

/// Drops store decorations: "Song (feat. X) [Remastered]" and "Song - Live".
String cleanTitle(String title) {
  final cleaned = title
      .replaceAll(RegExp(r'\s*[\(\[（【].*?[\)\]）】]'), '')
      .replaceAll(RegExp(r'\s+-\s+.*$'), '')
      .trim();
  return cleaned.isEmpty ? title.trim() : cleaned;
}

/// First name of "A, B & C" or "A feat. B".
String primaryArtist(String artist) => artist
    .split(RegExp(r'\s*(?:,|&|;|、|\bfeat\b\.?|\bft\b\.?|\bfeaturing\b)\s*', caseSensitive: false))
    .first
    .trim();

String normalize(String s) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿ';
  const to = 'aaaaaaceeeeiiiinoooooouuuuyy';
  final out = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    out.write(i < 0 ? c : to[i]);
  }
  return out.toString().replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true), '');
}

class LrclibException implements Exception {
  const LrclibException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Lrclib {
  Lrclib({Future<String> Function(Uri)? fetch}) : _fetch = fetch ?? _httpGet;

  final Future<String> Function(Uri) _fetch;

  static Future<String> _httpGet(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'lyrics-app/0.1';
    try {
      return await () async {
        final response = await (await client.getUrl(uri)).close();
        final body = await response.transform(utf8.decoder).join();
        if (response.statusCode != 200) {
          throw LrclibException('LRCLIB answered ${response.statusCode}');
        }
        return body;
      }()
          .timeout(const Duration(seconds: 20));
    } on LrclibException {
      rethrow;
    } on TimeoutException {
      throw const LrclibException('LRCLIB took too long to answer');
    } on IOException {
      throw const LrclibException('Could not reach LRCLIB');
    } finally {
      client.close(force: true);
    }
  }

  Future<List<LyricsVersion>> _search(Map<String, String> query) async {
    final Object? json;
    try {
      json = jsonDecode(await _fetch(Uri.https('lrclib.net', '/api/search', query)));
    } on FormatException {
      throw const LrclibException('LRCLIB sent an unreadable answer');
    }
    if (json is! List) throw const LrclibException('LRCLIB sent an unreadable answer');
    return [for (final row in json) LyricsVersion.fromJson(row as Map<String, dynamic>)];
  }

  /// Synced versions of a track, best first. Tries the exact names, then
  /// simplified ones, and stops once one fits the track's length.
  Future<List<LyricsVersion>> find(String title, String artist, double duration) async {
    final titles = {title.trim(), cleanTitle(title)};
    final artists = {artist.trim(), primaryArtist(artist)};
    final found = <int, LyricsVersion>{};
    for (final t in titles) {
      for (final a in artists) {
        for (final v in await _search({'track_name': t, 'artist_name': a})) {
          // The search is fuzzy; require both names to really be there.
          if (normalize(v.title).contains(normalize(cleanTitle(title))) &&
              normalize(v.artist).contains(normalize(primaryArtist(artist)))) {
            found[v.id] = v;
          }
        }
        final ranked = rankVersions(found.values, duration);
        if (ranked.isNotEmpty &&
            (duration <= 0 || (ranked.first.duration - duration).abs() <= sameRecordingSeconds)) {
          return ranked;
        }
      }
    }
    return rankVersions(found.values, duration);
  }

  /// Free-text search for the manual picker, for example to use the original
  /// song's lyrics with a cover.
  Future<List<LyricsVersion>> searchText(String text, double duration) async =>
      rankVersions(await _search({'q': text}), duration);
}
