import SwiftUI

/// Give each native menu item a title. An inline SwiftUI Picker inside a Menu
/// can show only the checkmark when hosted in a menu bar window.
struct WakeWordPicker: NSViewRepresentable {
    @Binding var selection: String
    let phrases: [String]

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.controlSize = .small
        button.setAccessibilityLabel("Wake word")
        button.target = context.coordinator
        button.action = #selector(Coordinator.choose(_:))
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.selection = $selection
        if button.itemTitles != phrases {
            button.removeAllItems()
            button.addItems(withTitles: phrases)
            button.invalidateIntrinsicContentSize()
        }
        if button.titleOfSelectedItem != selection {
            button.selectItem(withTitle: selection)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator($selection) }

    @MainActor
    final class Coordinator: NSObject {
        var selection: Binding<String>

        init(_ selection: Binding<String>) { self.selection = selection }

        @objc func choose(_ sender: NSPopUpButton) {
            guard let phrase = sender.titleOfSelectedItem, phrase != selection.wrappedValue else { return }
            selection.wrappedValue = phrase
        }
    }
}
