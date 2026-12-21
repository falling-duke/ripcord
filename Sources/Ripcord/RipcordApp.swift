import SwiftUI

@main
struct RipcordApp: App {
    @StateObject private var model = Model()

    init() {
        // `Ripcord --dump <file>` writes Skydive's menu commands, for when their names change.
        if let flag = CommandLine.arguments.firstIndex(of: "--dump"), CommandLine.arguments.count > flag + 1 {
            try? ("accessibility allowed: \(AXIsProcessTrusted())\n" + (Skydive.tree?.menuDump ?? "Skydive is not running"))
                .write(toFile: CommandLine.arguments[flag + 1], atomically: true, encoding: .utf8)
            exit(0)
        }
        // New icons land on the far left, where a full menu bar hides them behind the notch.
        // This starts ours about 250 pt from the right edge; dragging it saves a real value over this.
        UserDefaults.standard.register(defaults: ["NSStatusItem Preferred Position Item-0": 250])
    }

    var body: some Scene {
        MenuBarExtra {
            Panel(model: model)
        } label: {
            Theme.glyph(model.glyph).accessibilityLabel("Ripcord")
        }
        .menuBarExtraStyle(.window)
    }
}
