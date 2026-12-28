import Foundation

enum Romanizer {
  static func romanize(_ line: String, japanese: Bool) -> String {
    let latin = japanese ? romaji(line) : line.applyingTransform(.toLatin, reverse: false) ?? line
    // Plain letters are easier to read at a glance than "hǎo" or "nahīṁ".
    return latin.applyingTransform(.stripDiacritics, reverse: false) ?? latin
  }

  /// Particles are sung differently from how they are spelled.
  private static let particles = ["は": "wa", "へ": "e", "を": "o"]
  private static let splitSmallTsu = "~tsu"

  /// Reads kanji in context, which a plain letter-by-letter transform cannot do.
  private static func romaji(_ line: String) -> String {
    let text = line as NSString
    let tokenizer = CFStringTokenizerCreate(
      nil, text, CFRange(location: 0, length: text.length), kCFStringTokenizerUnitWordBoundary,
      Locale(identifier: "ja") as CFLocale)
    var words: [String] = []
    while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
      let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
      let original = text.substring(with: NSRange(location: range.location, length: range.length))
      let isLatin = original.unicodeScalars.allSatisfy { $0.isASCII }
      let reading =
        isLatin
        ? nil
        : CFStringTokenizerCopyCurrentTokenAttribute(
          tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? String
      let word = particles[original] ?? reading ?? original
      if let last = words.last, last.hasSuffix(splitSmallTsu) {
        // A verb cut after its small tsu: "i~tsu" + "ta" is "itta".
        let stem = last.dropLast(splitSmallTsu.count)
        let doubled = word.hasPrefix("ch") ? "t" : word.prefix(1)
        words[words.count - 1] = reading == nil ? stem + " " + word : stem + doubled + word
      } else {
        words.append(word)
      }
    }
    return words.joined(separator: " ")
      .replacingOccurrences(of: splitSmallTsu, with: "")
      .applyingTransform(.fullwidthToHalfwidth, reverse: false)!
      .replacingOccurrences(of: "､", with: ",")
      .replacingOccurrences(of: "｡", with: ".")
      .replacingOccurrences(of: " +([,.!?)])", with: "$1", options: .regularExpression)
      .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
      .trimmingCharacters(in: .whitespaces)
  }
}
