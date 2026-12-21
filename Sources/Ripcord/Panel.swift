import SwiftUI

/// The dropdown under the menu bar icon.
struct Panel: View {
    @ObservedObject var model: Model

    private var dot: Color {
        if model.problem != nil { return Theme.amber }
        if !model.listening { return Theme.haze }
        return model.skydiveOn ? Theme.ember : .green
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Theme.glyph(model.glyph)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .frame(width: 38, height: 38)
                    .glassEffect(.regular, in: .rect(cornerRadius: 11))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ripcord").font(.headline)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Circle().fill(dot).frame(width: 6, height: 6).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1.5 }
                        Text(model.status)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .layoutPriority(1)
                Spacer(minLength: 0)
                Toggle("Listen for the wake word", isOn: $model.listening)
                    .labelsHidden()
                    .fixedSize()
                    .controlSize(.small)
            }
            .padding(.bottom, 12)

            if model.needsPermission {
                Button(action: model.openPrivacySettings) {
                    Text("Open Privacy Settings").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.regular)
                .padding(.bottom, 12)
            }

            Divider().padding(.bottom, 4)

            Row(symbol: "waveform") {
                Text("Wake word").fontWeight(.medium)
                Spacer()
                Menu {
                    Picker("Wake word", selection: $model.wakeWord) {
                        ForEach(wakeWords, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } label: {
                    HStack(spacing: 4) {
                        Text(model.wakeWord)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(.secondary)
                    .contentShape(.rect)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Wake word")
            }
            Row(symbol: "leaf") {
                Toggle(isOn: $model.saveTokens) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Save tokens").fontWeight(.medium)
                        Text("Pauses Skydive between questions.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .controlSize(.regular)  // keeps the label's type at body size
                }
                .controlSize(.small)
            }

            Divider().padding(.vertical, 4)

            UpdatesRow(checker: model.updates)

            Divider().padding(.vertical, 4)

            HStack {
                Action(symbol: "arrow.up.forward.square", title: model.skydiveOn ? "Close Skydive" : "Open Skydive",
                       action: model.toggleSkydive)
                Spacer()
                Action(symbol: "power", title: "Quit Ripcord") { NSApp.terminate(nil) }
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.switch)
        .tint(Theme.sky)
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .frame(width: 326)
    }
}

private struct UpdatesRow: View {
    @ObservedObject var checker: UpdateChecker

    var body: some View {
        Row(symbol: "arrow.down.circle") {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Button("Check for Updates") { checker.check() }
                        .disabled(checker.status == .checking)
                        .help("Check GitHub for a new version of Ripcord")
                    Spacer()
                    Text("v\(checker.currentVersion)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Current version \(checker.currentVersion)")
                }
                Toggle("Check GitHub daily", isOn: $checker.daily)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Group {
                    switch checker.status {
                    case .idle: EmptyView()
                    case .checking: Text("Checking GitHub…")
                    case .current: Text("Ripcord is up to date.")
                    case .failed: Text("Couldn’t check for updates. Try again later.")
                    case .available(let version):
                        Button {
                            NSWorkspace.shared.open(UpdateChecker.releasePage)
                        } label: {
                            Label("View Ripcord \(version) on GitHub", systemImage: "arrow.up.right")
                        }
                        .buttonStyle(.link)
                    }
                }
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A line of the panel with its symbol in a fixed column, so every title starts at the same x.
private struct Row<Content: View>: View {
    let symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            content
        }
        .padding(.vertical, 6)
    }
}

/// A symbol and a title you can click, lit while the pointer is over it like a menu item.
private struct Action: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Row(symbol: symbol) {
                Text(title).fontWeight(.medium)
            }
            .padding(.horizontal, 6)
            .background(.primary.opacity(hovered ? 0.08 : 0), in: .rect(cornerRadius: 6))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -6)
        .onHover { hovered = $0 }
    }
}
