import XCTest

@testable import Runner

class RomanizerTests: XCTestCase {
  func testJapaneseKanjiAreReadInContext() {
    let result = Romanizer.romanize("今日は東京で日本語を話します", japanese: true)
    XCTAssertTrue(result.hasPrefix("kyou wa toukyou de"), result)
    XCTAssertTrue(result.contains("go o hanashi"), result)
  }

  func testJapaneseSmallTsuAndPunctuation() {
    XCTAssertEqual(Romanizer.romanize("学校へ行った", japanese: true), "gakkou e itta")
    XCTAssertEqual(Romanizer.romanize("これはテストです、ありがとう！", japanese: true), "kore wa tesuto desu, arigatou!")
  }

  func testChineseAndHindi() {
    let chinese = Romanizer.romanize("你好世界", japanese: false)
    XCTAssertEqual(chinese, "ni hao shi jie")
    let hindi = Romanizer.romanize("नमस्ते दुनिया", japanese: false)
    XCTAssertEqual(hindi, "namaste duniya")
  }

  func testEmptyAndLatinLinesSurvive() {
    XCTAssertEqual(Romanizer.romanize("", japanese: true), "")
    XCTAssertEqual(Romanizer.romanize("Hello, world!", japanese: true).replacingOccurrences(of: " ", with: ""), "Hello,world!")
  }
}
