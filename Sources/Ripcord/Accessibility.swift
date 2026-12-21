import ApplicationServices

/// Skydive has no API, so Ripcord uses its menu commands the way a person would: through the accessibility tree.
extension AXUIElement {
    private func attribute<T>(_ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success else { return nil }
        return value as? T
    }

    var title: String { attribute(kAXTitleAttribute) ?? "" }
    var isEnabled: Bool { attribute(kAXEnabledAttribute) ?? false }
    var children: [AXUIElement] { attribute(kAXChildrenAttribute) ?? [] }

    /// A command in one of the app's menus, e.g. `menuItem("Session", "Stop Voice")`.
    /// Only walks that one menu, so asking every second costs a handful of calls.
    func menuItem(_ menu: String, _ item: String) -> AXUIElement? {
        let bar: AXUIElement? = attribute(kAXMenuBarAttribute)
        return bar?.children.first { $0.title == menu }?
            .children.first?  // the AXMenu inside the menu bar item
            .children.first { $0.title == item }
    }

    @discardableResult
    func press() -> Bool {
        AXUIElementPerformAction(self, kAXPressAction as CFString) == .success
    }

    /// What `Ripcord --dump <file>` writes: every menu command, for finding Skydive's new names after an update.
    var menuDump: String {
        let bar: AXUIElement? = attribute(kAXMenuBarAttribute)
        return (bar?.children ?? []).map { menu in
            let items = menu.children.first?.children.map { "  \($0.title)\($0.isEnabled ? "" : " (disabled)")" } ?? []
            return ([menu.title] + items.filter { $0.count > 2 }).joined(separator: "\n")
        }.joined(separator: "\n")
    }
}
