import XCTest
@testable import Ripcord

final class ClassifyTests: XCTestCase {
    func testWake() {
        XCTAssertEqual(classify("Hey Skydive", wake: "Hey Skydive"), .wake)
        XCTAssertEqual(classify("um, hey sky dive open Safari", wake: "Hey Skydive"), .wake)
        XCTAssertEqual(classify("Okay, Skydive.", wake: "OK Skydive"), .wake)
        XCTAssertEqual(classify("hey Jarvis", wake: "Hey Jarvis"), .wake)
    }

    func testClose() {
        XCTAssertEqual(classify("Goodbye Skydive", wake: "Hey Skydive"), .close)
        XCTAssertEqual(classify("ok bye, sky dive", wake: "Hey Skydive"), .close)
        XCTAssertEqual(classify("goodbye computer", wake: "Hey Computer"), .close)
    }

    func testIgnoresEverythingElse() {
        XCTAssertNil(classify("I went skydiving last year", wake: "Hey Skydive"))
        XCTAssertNil(classify("hey Jarvis", wake: "Hey Skydive"))
        XCTAssertNil(classify("", wake: "Hey Skydive"))
    }

    func testClosePhraseUsesTheChosenName() {
        XCTAssertEqual(closePhrase(for: "Wake up Skydive"), "Goodbye Skydive")
        XCTAssertEqual(closePhrase(for: "Hey Sky"), "Goodbye Sky")
    }
}
