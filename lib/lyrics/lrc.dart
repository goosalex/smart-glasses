/// One lyric line and the moment in the song when it starts.
class LyricLine {
  const LyricLine(this.start, this.text);
  final Duration start;
  final String text;
}

final _tag = RegExp(r'\[(\d+):(\d{1,2})(?:[.:](\d{1,3}))?\]');
final _offsetTag = RegExp(r'^\[offset:\s*([+-]?\d+)\s*\]', caseSensitive: false);
final _wordTag = RegExp(r'<\d+:\d{1,2}(?:[.:]\d{1,3})?>');

/// Parses LRC text. A line may carry several time tags (a repeated chorus).
/// Empty lines are kept because they mark instrumental breaks.
List<LyricLine> parseLrc(String source) {
  final lines = <LyricLine>[];
  var offset = Duration.zero;
  for (final raw in source.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    final offsetMatch = _offsetTag.firstMatch(line);
    if (offsetMatch != null) {
      // By LRC convention a positive offset makes lyrics appear sooner.
      offset = Duration(milliseconds: int.parse(offsetMatch[1]!));
      continue;
    }
    final starts = <Duration>[];
    var end = 0;
    for (var m = _tag.matchAsPrefix(line); m != null; m = _tag.matchAsPrefix(line, end)) {
      starts.add(Duration(
        minutes: int.parse(m[1]!),
        seconds: int.parse(m[2]!),
        milliseconds: int.parse((m[3] ?? '0').padRight(3, '0')),
      ));
      end = m.end;
      while (end < line.length && line[end] == ' ') {
        end++;
      }
    }
    if (starts.isEmpty) continue;
    final text = line.substring(end).replaceAll(_wordTag, '').replaceAll(RegExp(r'\s+'), ' ').trim();
    lines.addAll(starts.map((s) => LyricLine(s, text)));
  }
  final shifted = [
    for (final l in lines)
      LyricLine(l.start > offset ? l.start - offset : Duration.zero, l.text),
  ];
  // List.sort is not stable, so break ties by original order.
  final order = List.generate(shifted.length, (i) => i)
    ..sort((a, b) {
      final byTime = shifted[a].start.compareTo(shifted[b].start);
      return byTime != 0 ? byTime : a.compareTo(b);
    });
  return [for (final i in order) shifted[i]];
}

/// Index of the line being sung at [position], or -1 before the first line.
int lineIndexAt(List<LyricLine> lines, Duration position) {
  var low = 0, high = lines.length;
  while (low < high) {
    final mid = (low + high) >> 1;
    if (lines[mid].start <= position) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low - 1;
}
