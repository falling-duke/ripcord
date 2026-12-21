import AVFoundation
import Accelerate
import Speech

/// Passive microphone: measures loudness only, and runs on-device speech
/// recognition just while someone is actually making sound.
final class Ear: @unchecked Sendable {
    var phrases: [String] = []
    /// Transcript so far, plus an id that stays the same for one utterance. Called on main.
    var onTranscript: (String, Int) -> Void = { _, _ in }

    private let engine = AVAudioEngine()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var preroll: [AVAudioPCMBuffer] = []
    private var noiseFloor: Float = 0.01
    private var lastLoud = 0.0, began = 0.0
    private var utterance = 0
    private var observer: NSObjectProtocol?

    var canRecognizeOnDevice: Bool { recognizer?.supportsOnDeviceRecognition ?? false }

    func start() throws {
        stop()
        let input = engine.inputNode
        input.installTap(onBus: 0, bufferSize: 4096, format: input.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            self?.hear(buffer)
        }
        engine.prepare()
        try engine.start()
        // Another app taking the mic (Skydive itself) or a new input device reconfigures the engine.
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in try? self?.start() }
    }

    func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        endUtterance()
        preroll.removeAll()
    }

    private func hear(_ buffer: AVAudioPCMBuffer) {
        guard let samples = buffer.floatChannelData?[0] else { return }
        var rms: Float = 0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(buffer.frameLength))
        let now = CACurrentMediaTime()

        // Self-calibrating threshold: follow the room when quiet, creep up when loud
        // so a fan that just switched on stops counting as speech after a while.
        let loud = rms > max(noiseFloor * 3, 0.002)
        if loud {
            lastLoud = now
            noiseFloor *= 1.002
        } else {
            noiseFloor = noiseFloor * 0.95 + rms * 0.05
        }

        if request == nil {
            guard loud else {
                // Keep the last half second so the first word isn't clipped.
                if let copy = buffer.copied() { preroll.append(copy) }
                if preroll.count > 6 { preroll.removeFirst() }
                return
            }
            beginUtterance(at: now)
        }
        request?.append(buffer)
        // shortcut: a phrase that straddles the 12 s cut is missed; overlap the windows if that shows up.
        if now - lastLoud > 1 || now - began > 12 { endUtterance() }
    }

    private func beginUtterance(at now: Double) {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true  // audio never leaves the Mac
        request.contextualStrings = phrases
        utterance += 1
        let id = utterance
        _ = recognizer?.recognitionTask(with: request) { [weak self] result, _ in
            guard let text = result?.bestTranscription.formattedString else { return }
            DispatchQueue.main.async { self?.onTranscript(text, id) }
        }
        preroll.forEach(request.append)
        preroll.removeAll()
        self.request = request
        began = now
    }

    private func endUtterance() {
        request?.endAudio()
        request = nil
    }
}

private extension AVAudioPCMBuffer {
    func copied() -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameLength),
              let from = floatChannelData, let to = copy.floatChannelData else { return nil }
        copy.frameLength = frameLength
        for channel in 0..<Int(format.channelCount) {
            to[channel].update(from: from[channel], count: Int(frameLength))
        }
        return copy
    }
}
