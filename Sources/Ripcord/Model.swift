import AVFoundation
import AppKit
import ApplicationServices
import SQLite3
import os
import ServiceManagement
import Speech

let wakeWords = [
    "Hey Skydive", "OK Skydive", "Yo Skydive", "Wake up Skydive",
    "Hey Sky", "Hey Diver", "Hey Computer", "Hey Jarvis",
]

enum Heard { case wake, close }

/// The name is the last word of the wake phrase: "Hey Skydive" closes with "Goodbye Skydive".
func closePhrase(for wake: String) -> String {
    "Goodbye " + (wake.split(separator: " ").last ?? "Skydive")
}

/// shortcut: plain substring match on English letters only; add per-phrase aliases if a word keeps getting misheard.
func classify(_ transcript: String, wake: String) -> Heard? {
    func squash(_ text: String) -> String {
        text.lowercased().filter(\.isLetter).replacingOccurrences(of: "okay", with: "ok")
    }
    let heard = squash(transcript)
    let name = squash(String(wake.split(separator: " ").last ?? ""))
    if heard.contains("bye" + name) { return .close }
    if heard.contains(squash(wake)) { return .wake }
    return nil
}

/// Skydive is OpenAI's app. Ripcord launches it when needed and then uses the commands in its Session menu.
/// Quitting it to end a session would work, but ChatGPT holds a socket to Skydive and throws an error dialog
/// when Skydive vanishes.
enum Skydive {
    static let bundleID = "com.openai.sky.dive"

    static var running: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
    }

    /// ChatGPT keeps the live copy in ~/.codex; the one inside ChatGPT.app is only the installer source.
    static var url: URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let live = home.appending(path: ".codex/skydive/Skydive.app")
        if FileManager.default.fileExists(atPath: live.path) { return live }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    static var tree: AXUIElement? {
        guard let app = running else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.5)  // a hung Skydive must not hang Ripcord
        return element
    }

    static func launch() {
        guard let url else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }

    /// A command in Skydive's Session menu, or nil while the menu doesn't offer it. The menu swaps
    /// "Start Voice" for "Stop Voice" as the mic turns on, so the titles double as Skydive's state.
    /// shortcut: these are OpenAI's menu titles and can change with a Skydive update;
    /// `Ripcord --dump <file>` prints the current ones.
    static func session(_ command: String) -> AXUIElement? { tree?.menuItem("Session", command) }
    static var voiceOn: Bool { session("Stop Voice") != nil }

    /// When Skydive last did something on the Mac. Its model logs "reasoning" several times a second for as
    /// long as a voice session is open, so only the other entries (commands and their results) count as work.
    /// shortcut: this reads OpenAI's private database, and its layout can change with a Skydive update.
    /// If it can't be read this answers "just now", so Save tokens stops closing Skydive instead of
    /// closing it in the middle of a task.
    static var lastCommand: Date {
        let tasks = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Application Support/\(bundleID)/Tasks")
        let newest = ((try? FileManager.default.contentsOfDirectory(at: tasks, includingPropertiesForKeys: nil)) ?? [])
            .map { $0.appending(path: "primary.sqlite3") }
            .max { modified($0) < modified($1) }
        var database: OpaquePointer?
        var query: OpaquePointer?
        defer { sqlite3_finalize(query); sqlite3_close(database) }
        let sql = """
            SELECT max(created) FROM (SELECT kind, created FROM history_items ORDER BY rowid DESC LIMIT 400)
            WHERE kind != 'reasoning'
            """
        guard let newest,
              sqlite3_open_v2(newest.path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(database, sql, -1, &query, nil) == SQLITE_OK,
              sqlite3_step(query) == SQLITE_ROW else { return Date() }
        return Date(timeIntervalSince1970: sqlite3_column_double(query, 0))  // NULL reads as 0: no commands lately
    }

    private static func modified(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

@MainActor
final class Model: ObservableObject {
    let updates = UpdateChecker()

    /// How long Skydive may sit with nobody speaking and nothing happening before Save tokens stops it.
    /// shortcut: Skydive thinking for longer than this before its first action, or talking for longer than
    /// this on headphones, gets cut off; raise it if that happens.
    static let idleLimit: TimeInterval = 30

    @Published var listening = UserDefaults.standard.object(forKey: "listening") as? Bool ?? true {
        didSet { UserDefaults.standard.set(listening, forKey: "listening"); applyListening() }
    }
    @Published var saveTokens = UserDefaults.standard.object(forKey: "saveTokens") as? Bool ?? true {
        didSet { UserDefaults.standard.set(saveTokens, forKey: "saveTokens") }
    }
    @Published var wakeWord = UserDefaults.standard.string(forKey: "wakeWord") ?? wakeWords[0] {
        didSet { UserDefaults.standard.set(wakeWord, forKey: "wakeWord"); ear.phrases = phrases }
    }
    @Published var skydiveOn = false
    @Published var problem: String?
    @Published var needsPermission = false

    private let ear = Ear()
    private var wokeByUs = false
    private var waking: Task<Void, Never>?
    private var wakeDeadline = Date.distantPast
    /// What Ripcord did and why, never what it heard: `/usr/bin/log show --predicate 'subsystem == "ripcord"' --last 10m`
    private let log = Logger(subsystem: "ripcord", category: "actions")
    private var trusted = AXIsProcessTrusted()
    private var lastSpeech = Date()
    private var actedOn = 0  // utterance already acted on, so its later partial results are ignored

    private var phrases: [String] { [wakeWord, closePhrase(for: wakeWord)] }

    var status: String {
        if let problem { return problem }
        if !listening { return "Paused" }
        return skydiveOn ? "Say “\(closePhrase(for: wakeWord))”" : "Listening for “\(wakeWord)”"
    }

    var glyph: String {
        if problem != nil { return "glyph-problem" }
        if !listening { return "glyph-off" }
        return skydiveOn ? "glyph-on" : "glyph-idle"
    }

    init() {
        if !UserDefaults.standard.bool(forKey: "registeredLoginItem") {
            UserDefaults.standard.set(true, forKey: "registeredLoginItem")
            try? SMAppService.mainApp.register()
        }
        ear.phrases = phrases
        ear.onTranscript = { [weak self] text, id in MainActor.assumeIsolated { self?.heard(text, id) } }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // Shows the system's "open Accessibility settings" prompt the first time only.
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        AVCaptureDevice.requestAccess(for: .audio) { _ in
            SFSpeechRecognizer.requestAuthorization { _ in
                DispatchQueue.main.async { self.applyListening() }
            }
        }
    }

    func toggleSkydive() {
        if skydiveOn { sleep("button") } else { wake("button") }
    }

    func openPrivacySettings() {
        let pane = AVCaptureDevice.authorizationStatus(for: .audio) != .authorized ? "Privacy_Microphone"
            : SFSpeechRecognizer.authorizationStatus() != .authorized ? "Privacy_SpeechRecognition"
            : "Privacy_Accessibility"
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }

    private func applyListening() {
        ear.stop()
        needsPermission = false
        problem = nil
        guard listening else { return }
        let mic = AVCaptureDevice.authorizationStatus(for: .audio)
        let speech = SFSpeechRecognizer.authorizationStatus()
        if mic == .notDetermined || speech == .notDetermined { return }  // still asking
        if mic != .authorized {
            problem = "Microphone access is off"; needsPermission = true
        } else if speech != .authorized {
            problem = "Speech recognition is off"; needsPermission = true
        } else if !trusted {
            problem = "Allow Accessibility so Ripcord can turn Skydive’s mic on"; needsPermission = true
        } else if !ear.canRecognizeOnDevice {
            problem = "On-device speech isn’t available on this Mac"
        } else if Skydive.url == nil {
            problem = "Skydive isn’t installed. Open it once from ChatGPT."
        } else {
            do { try ear.start() } catch { problem = "Couldn’t open the microphone" }
        }
    }

    /// Starts Skydive if it isn't running, then turns its voice on.
    private func wake(_ reason: String) {
        log.notice("start voice (\(reason, privacy: .public)), skydive running: \(Skydive.running != nil)")
        wokeByUs = true
        lastSpeech = Date()
        wakeDeadline = Date() + 15
        // A cold launch may turn voice on by itself; pressing Start Voice in that same moment would land on
        // Stop Voice. So after a launch, press only once the command has been there for two looks in a row.
        var settled = Skydive.running != nil
        if !settled { Skydive.launch() }
        waking?.cancel()
        waking = Task {
            for _ in 0..<50 {  // 15 s covers a cold launch
                if Task.isCancelled || Skydive.voiceOn { break }
                if Skydive.session("Start Voice") == nil {
                    settled = false
                } else if settled {
                    Skydive.session("Start Voice")?.press()
                    break
                } else {
                    settled = true
                }
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }

    private func sleep(_ reason: String) {
        log.notice("stop (\(reason, privacy: .public))")
        waking?.cancel()
        wakeDeadline = .distantPast
        lastSpeech = Date()  // Skydive takes a second to report voice as off; don't stop it twice meanwhile
        Skydive.session("Stop Skydive and Hide Composer")?.press()
    }

    private func heard(_ text: String, _ utterance: Int) {
        lastSpeech = Date()  // any recognised words, from anyone, mean the conversation is still going
        guard utterance != actedOn, let heard = classify(text, wake: wakeWord) else { return }
        actedOn = utterance
        switch heard {
        case .wake: wake("wake word")
        case .close: sleep("goodbye")
        }
    }

    private func tick() {
        if AXIsProcessTrusted() != trusted {
            trusted.toggle()
            applyListening()
        }
        let on = trusted && Skydive.voiceOn
        if on != skydiveOn { skydiveOn = on }  // publishing every second would redraw the icon for nothing
        guard on else {
            if Date() > wakeDeadline { wokeByUs = false }  // while a wake is still in flight, voice isn't on yet
            return
        }
        // Only auto-stop sessions the wake word started, never one the user started by hand.
        guard saveTokens, listening, wokeByUs else { return }
        if Date().timeIntervalSince(max(lastSpeech, Skydive.lastCommand)) > Self.idleLimit {
            Speaker.hush(for: 1.2)  // an unprompted chime half a minute after you stop talking is just noise
            sleep("idle")
        }
    }
}
