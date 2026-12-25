import AudioToolbox
import CoreAudio
import Foundation

public protocol VolumeControlling: Sendable {
    func snapshot() -> HUDVolumeSnapshot
    func setVolumeScalar(_ scalar: Float)
    func setMuted(_ muted: Bool)
}

public struct SystemVolumeController: VolumeControlling {
    public init() {}

    public func snapshot() -> HUDVolumeSnapshot {
        guard let deviceID = defaultOutputDeviceID() else {
            return .unavailable
        }
        let scalar = readVolumeScalar(deviceID: deviceID)
        let muted = readMute(deviceID: deviceID)
        let canControl = scalar != nil || muted != nil
        return HUDVolumeSnapshot(
            scalar: scalar ?? 0,
            isMuted: muted ?? false,
            canControl: canControl
        )
    }

    public func setVolumeScalar(_ scalar: Float) {
        guard let deviceID = defaultOutputDeviceID() else { return }
        let clamped = min(1, max(0, scalar))
        if writeVirtualMainVolume(deviceID: deviceID, scalar: clamped) {
            unmuteIfNeeded(deviceID: deviceID, scalar: clamped)
            return
        }
        _ = writeChannelVolumeScalars(deviceID: deviceID, scalar: clamped)
        unmuteIfNeeded(deviceID: deviceID, scalar: clamped)
    }

    private func unmuteIfNeeded(deviceID: AudioDeviceID, scalar: Float) {
        guard scalar > 0, readMute(deviceID: deviceID) == true else { return }
        setMuted(false)
    }

    public func setMuted(_ muted: Bool) {
        guard let deviceID = defaultOutputDeviceID() else { return }
        _ = writeMute(deviceID: deviceID, muted: muted)
    }

    private func defaultOutputDeviceID() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != kAudioObjectUnknown else { return nil }
        return deviceID
    }

    private func readVolumeScalar(deviceID: AudioDeviceID) -> Float? {
        if let virtual = readVirtualMainVolume(deviceID: deviceID) {
            return virtual
        }
        return readAverageChannelVolumeScalar(deviceID: deviceID)
    }

    private func readVirtualMainVolume(deviceID: AudioDeviceID) -> Float? {
        var scalar = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &scalar)
        guard status == noErr else { return nil }
        return scalar
    }

    private func readAverageChannelVolumeScalar(deviceID: AudioDeviceID) -> Float? {
        let channels = outputVolumeChannels(deviceID: deviceID)
        guard !channels.isEmpty else { return nil }
        var sum: Float = 0
        var count = 0
        for channel in channels {
            if let value = readChannelVolumeScalar(deviceID: deviceID, channel: channel) {
                sum += value
                count += 1
            }
        }
        guard count > 0 else { return nil }
        return sum / Float(count)
    }

    private func readChannelVolumeScalar(deviceID: AudioDeviceID, channel: UInt32) -> Float? {
        var scalar = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: channel
        )
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &scalar)
        guard status == noErr else { return nil }
        return scalar
    }

    private func outputVolumeChannels(deviceID: AudioDeviceID) -> [UInt32] {
        outputChannels(
            deviceID: deviceID,
            selector: kAudioDevicePropertyVolumeScalar,
            masterElement: kAudioObjectPropertyElementMain,
            stereoElements: [1, 2]
        )
    }

    private func outputMuteChannels(deviceID: AudioDeviceID) -> [UInt32] {
        outputChannels(
            deviceID: deviceID,
            selector: kAudioDevicePropertyMute,
            masterElement: kAudioObjectPropertyElementMain,
            stereoElements: [1, 2]
        )
    }

    private func outputChannels(
        deviceID: AudioDeviceID,
        selector: AudioObjectPropertySelector,
        masterElement: AudioObjectPropertyElement,
        stereoElements: [UInt32]
    ) -> [UInt32] {
        var masterAddress = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: masterElement
        )
        if AudioObjectHasProperty(deviceID, &masterAddress) {
            return [masterElement]
        }
        return stereoElements.filter { channel in
            var address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: channel
            )
            return AudioObjectHasProperty(deviceID, &address)
        }
    }

    private func writeVirtualMainVolume(deviceID: AudioDeviceID, scalar: Float) -> Bool {
        var value = scalar
        var size = UInt32(MemoryLayout<Float32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return false }
        let status = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value)
        return status == noErr
    }

    private func writeChannelVolumeScalars(deviceID: AudioDeviceID, scalar: Float) -> Bool {
        let channels = outputVolumeChannels(deviceID: deviceID)
        guard !channels.isEmpty else { return false }
        var ok = false
        for channel in channels {
            var value = scalar
            let size = UInt32(MemoryLayout<Float32>.size)
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: channel
            )
            if AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value) == noErr {
                ok = true
            }
        }
        return ok
    }

    private func readMute(deviceID: AudioDeviceID) -> Bool? {
        let channels = outputMuteChannels(deviceID: deviceID)
        guard !channels.isEmpty else { return nil }
        for channel in channels {
            if let muted = readChannelMute(deviceID: deviceID, channel: channel) {
                return muted
            }
        }
        return nil
    }

    private func readChannelMute(deviceID: AudioDeviceID, channel: UInt32) -> Bool? {
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: channel
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return nil }
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted)
        guard status == noErr else { return nil }
        return muted != 0
    }

    private func writeMute(deviceID: AudioDeviceID, muted: Bool) -> Bool {
        let channels = outputMuteChannels(deviceID: deviceID)
        guard !channels.isEmpty else { return false }
        var ok = false
        for channel in channels {
            if writeChannelMute(deviceID: deviceID, channel: channel, muted: muted) {
                ok = true
            }
        }
        return ok
    }

    private func writeChannelMute(deviceID: AudioDeviceID, channel: UInt32, muted: Bool) -> Bool {
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: channel
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return false }
        return AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value) == noErr
    }
}

extension SystemVolumeController {
    internal func resolvedOutputVolumeChannels(deviceID: AudioDeviceID) -> [UInt32] {
        outputVolumeChannels(deviceID: deviceID)
    }

    internal func resolvedOutputMuteChannels(deviceID: AudioDeviceID) -> [UInt32] {
        outputMuteChannels(deviceID: deviceID)
    }
}