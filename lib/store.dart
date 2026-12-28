import 'dart:convert';
import 'dart:io';

import 'lyrics/lrclib.dart';

/// Per-song memory: the lyrics in use and the timing correction.
class SongMemory {
  SongMemory({this.version, this.shift = Duration.zero});
  LyricsVersion? version;
  Duration shift;
}

/// A single JSON file. Enough for one person's library.
class Store {
  Store(this._file);

  final File _file;
  final _songs = <String, SongMemory>{};
  Future<void> _writing = Future.value();

  Future<void> load() async {
    try {
      final json = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      json.forEach((key, value) {
        final version = value['version'];
        _songs[key] = SongMemory(
          version: version == null ? null : LyricsVersion.fromJson(version as Map<String, dynamic>),
          shift: Duration(milliseconds: value['shiftMs'] as int),
        );
      });
    } on PathNotFoundException {
      // First launch.
    } on Object {
      // Unreadable file: keep a copy instead of silently overwriting it.
      _songs.clear();
      await _file.rename('${_file.path}.broken');
    }
  }

  SongMemory song(String key) => _songs.putIfAbsent(key, SongMemory.new);

  Future<void> save() => _writing = _writing.then((_) => _write(), onError: (_) => _write());

  Future<void> _write() async {
    final json = {
      for (final e in _songs.entries)
        if (e.value.version != null || e.value.shift != Duration.zero)
          e.key: {'version': e.value.version?.toJson(), 'shiftMs': e.value.shift.inMilliseconds},
    };
    final temporary = File('${_file.path}.tmp');
    await temporary.writeAsString(jsonEncode(json), flush: true);
    await temporary.rename(_file.path);
  }
}
