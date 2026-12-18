import Foundation
import CoreMIDI

public enum CoreMIDIPadError: Error, Sendable {
    case clientCreationFailed(OSStatus)
    case outputPortCreationFailed(OSStatus)
    case destinationNotFound(String)
}

public final class CoreMIDIPadOutput: MIDIPadOutput, @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.wonderland.auraplayer.midi", qos: .userInitiated)
    private var clientRef: MIDIClientRef = 0
    private var outPortRef: MIDIPortRef = 0
    private var destinationRef: MIDIEndpointRef = 0
    private var config = MIDIOutputConfig()
    private var activeNotes = Set<UInt16>()

    public init() {}

    public func setConfig(_ config: MIDIOutputConfig) async throws {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    try self.ensurePorts()
                    if self.config.isEnabled && !config.isEnabled {
                        self.sendAllNotesOffLocked(channel: self.config.channel)
                    }
                    self.config = config
                    if let name = config.destinationName {
                        self.destinationRef = try self.resolveDestination(named: name)
                    } else {
                        self.destinationRef = 0
                    }
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public func sendNoteOn(channel: UInt8, note: UInt8, velocity: UInt8) async {
        queue.async {
            guard self.config.isEnabled, self.destinationRef != 0 else { return }
            let ch = channel & 0x0F
            let key = (UInt16(ch) << 8) | UInt16(note & 0x7F)
            self.activeNotes.insert(key)
            self.sendPacket(bytes: [0x90 | ch, note & 0x7F, velocity & 0x7F])
        }
    }

    public func sendNoteOff(channel: UInt8, note: UInt8) async {
        queue.async {
            guard self.destinationRef != 0 else { return }
            let ch = channel & 0x0F
            let key = (UInt16(ch) << 8) | UInt16(note & 0x7F)
            self.activeNotes.remove(key)
            self.sendPacket(bytes: [0x80 | ch, note & 0x7F, 0x00])
        }
    }

    public func sendCC(channel: UInt8, controller: UInt8, value: UInt8) async {
        queue.async {
            guard self.config.isEnabled, self.destinationRef != 0 else { return }
            let ch = channel & 0x0F
            self.sendPacket(bytes: [0xB0 | ch, controller & 0x7F, value & 0x7F])
        }
    }

    private func ensurePorts() throws {
        if clientRef == 0 {
            let status = MIDIClientCreateWithBlock("AuraPadMIDI" as CFString, &clientRef, nil)
            guard status == noErr else { throw CoreMIDIPadError.clientCreationFailed(status) }
        }
        if outPortRef == 0 {
            let status = MIDIOutputPortCreate(clientRef, "AuraPadOut" as CFString, &outPortRef)
            guard status == noErr else { throw CoreMIDIPadError.outputPortCreationFailed(status) }
        }
    }

    private func resolveDestination(named target: String) throws -> MIDIEndpointRef {
        let count = MIDIGetNumberOfDestinations()
        for i in 0..<count {
            let endpoint = MIDIGetDestination(i)
            var name: Unmanaged<CFString>?
            MIDIObjectGetStringProperty(endpoint, kMIDIPropertyDisplayName, &name)
            if let display = name?.takeRetainedValue() as String?, display == target {
                return endpoint
            }
        }
        throw CoreMIDIPadError.destinationNotFound(target)
    }

    private func sendAllNotesOffLocked(channel: UInt8) {
        let ch = channel & 0x0F
        for key in activeNotes where UInt8(key >> 8) == ch {
            let note = UInt8(key & 0x7F)
            sendPacket(bytes: [0x80 | ch, note, 0x00])
        }
        activeNotes.removeAll()
    }

    private func sendPacket(bytes: [UInt8]) {
        guard outPortRef != 0, destinationRef != 0 else { return }
        var packetList = MIDIPacketList()
        guard !bytes.isEmpty else { return }
        let packet = MIDIPacketListInit(&packetList)
        _ = MIDIPacketListAdd(&packetList, MemoryLayout<MIDIPacketList>.size, packet, 0, bytes.count, bytes)
        MIDISend(outPortRef, destinationRef, &packetList)
    }
}
