import CoreAudio
import Foundation

enum Speaker {
    /// Mutes the Mac's output for a moment, to swallow the chime Skydive plays when its voice turns off.
    /// Skydive has no setting for that chime. Does nothing if the output is already muted or has no mute control.
    /// shortcut: this silences everything, so music or a call drops out for the same moment; muting only
    /// Skydive needs a process audio tap and the system-audio permission that comes with it.
    static func hush(for seconds: TimeInterval) {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr
        else { return }

        address.mSelector = kAudioDevicePropertyMute
        address.mScope = kAudioDevicePropertyScopeOutput
        var muted: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &muted) == noErr, muted == 0 else { return }

        var value: UInt32 = 1
        guard AudioObjectSetPropertyData(device, &address, 0, nil, size, &value) == noErr else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            value = 0
            AudioObjectSetPropertyData(device, &address, 0, nil, size, &value)
        }
    }
}
