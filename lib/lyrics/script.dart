enum Script { latin, arabic, hebrew, japanese, chinese, other }

final _latin = RegExp(r'\p{Script=Latin}', unicode: true);
final _arabic = RegExp(r'\p{Script=Arabic}', unicode: true);
final _hebrew = RegExp(r'\p{Script=Hebrew}', unicode: true);
final _kana = RegExp(r'[\p{Script=Hiragana}\p{Script=Katakana}]', unicode: true);
final _han = RegExp(r'\p{Script=Han}', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);

/// The main script of a whole song. Judged per song, not per line, because a
/// Japanese line written only in kanji would otherwise be read as Chinese.
Script scriptOf(String text) {
  int count(RegExp r) => r.allMatches(text).length;
  final letters = count(_letter);
  if (letters == 0) return Script.latin;
  final kana = count(_kana), han = count(_han);
  final counts = {
    Script.latin: count(_latin),
    Script.arabic: count(_arabic),
    Script.hebrew: count(_hebrew),
    kana > 0 ? Script.japanese : Script.chinese: kana + han,
  };
  counts[Script.other] = letters - counts.values.reduce((a, b) => a + b);
  return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

/// Arabic and Hebrew omit most vowels, so automatic romanization is unreadable.
/// Those songs keep their original script.
bool canRomanize(Script s) => s != Script.latin && s != Script.arabic && s != Script.hebrew;

/// What the native romanizer needs to know for a song in [s].
String romanizerMode(Script s) => s == Script.japanese ? 'japanese' : 'generic';
