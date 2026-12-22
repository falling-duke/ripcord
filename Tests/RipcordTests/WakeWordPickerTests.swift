import SwiftUI
import XCTest
@testable import Ripcord

final class WakeWordPickerTests: XCTestCase {
    @MainActor
    private func findButton(_ view: NSView) -> NSPopUpButton? {
        if let button = view as? NSPopUpButton { return button }
        for child in view.subviews {
            if let button = findButton(child) { return button }
        }
        return nil
    }

    @MainActor
    func testMenuLabelsAndSelection() async throws {
        _ = NSApplication.shared
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            var phrase = "Hey Computer"
            let binding = Binding(get: { phrase }, set: { phrase = $0 })
            let host = NSHostingView(rootView: WakeWordPicker(selection: binding, phrases: wakeWords))
            host.appearance = NSAppearance(named: appearance)
            host.frame = NSRect(x: 0, y: 0, width: 170, height: 32)
            host.layoutSubtreeIfNeeded()
            let button = try XCTUnwrap(findButton(host))
            XCTAssertEqual(button.itemTitles, wakeWords)
            XCTAssertEqual(button.titleOfSelectedItem, "Hey Computer")
            XCTAssertEqual(button.accessibilityLabel(), "Wake word")
            XCTAssertFalse(button.pullsDown)
            XCTAssertFalse(button.itemArray.contains { $0.title.isEmpty || $0.isHidden || !$0.isEnabled })
            let action = try XCTUnwrap(button.action)
            for word in wakeWords {
                button.selectItem(withTitle: word)
                XCTAssertTrue(button.sendAction(action, to: button.target))
                XCTAssertEqual(phrase, word)
            }
            host.rootView = WakeWordPicker(selection: .constant("Hey Computer"), phrases: wakeWords)
            host.layoutSubtreeIfNeeded()
            let updated = try XCTUnwrap(findButton(host))
            XCTAssertEqual(updated.titleOfSelectedItem, "Hey Computer")
            XCTAssertEqual(updated.itemTitles, wakeWords)
        }
    }
}
