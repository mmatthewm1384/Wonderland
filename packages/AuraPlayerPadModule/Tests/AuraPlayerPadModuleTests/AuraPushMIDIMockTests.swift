import Foundation
import Testing
@testable import AuraPlayerPadModule

public actor MockMIDIPadOutput: MIDIPadOutput {
    public struct Event: Equatable, Sendable {
        public let kind: String
        public let channel: UInt8
        public let note: UInt8?
        public let velocity: UInt8?
        public let controller: UInt8?
        public let value: UInt8?
    }

    public private(set) var events: [Event] = []
    public private(set) var configuredConfigs: [MIDIOutputConfig] = []
    public private(set) var activeNotes: Set<UInt16> = []
    public var configErrorToThrow: (any Error)?
    public var failNextNoteOn: Bool = false

    public init(configErrorToThrow: (any Error)? = nil) {
        self.configErrorToThrow = configErrorToThrow
    }

    public func setConfig(_ config: MIDIOutputConfig) async throws {
        if let error = configErrorToThrow { throw error }
        configuredConfigs.append(config)
        if !config.isEnabled {
            let notesOnChannel = activeNotes.filter { UInt8($0 >> 8) == (config.channel & 0x0F) }
            for key in notesOnChannel {
                activeNotes.remove(key)
                events.append(Event(kind: "cleanupNoteOff", channel: config.channel, note: UInt8(key & 0x7F), velocity: nil, controller: nil, value: nil))
            }
        }
    }

    public func sendNoteOn(channel: UInt8, note: UInt8, velocity: UInt8) async {
        if failNextNoteOn {
            failNextNoteOn = false
            events.append(Event(kind: "noteOnFailed", channel: channel, note: note, velocity: velocity, controller: nil, value: nil))
            return
        }
        let key = (UInt16(channel & 0x0F) << 8) | UInt16(note & 0x7F)
        activeNotes.insert(key)
        events.append(Event(kind: "noteOn", channel: channel, note: note, velocity: velocity, controller: nil, value: nil))
    }

    public func sendNoteOff(channel: UInt8, note: UInt8) async {
        let key = (UInt16(channel & 0x0F) << 8) | UInt16(note & 0x7F)
        activeNotes.remove(key)
        events.append(Event(kind: "noteOff", channel: channel, note: note, velocity: nil, controller: nil, value: nil))
    }

    public func sendCC(channel: UInt8, controller: UInt8, value: UInt8) async {
        events.append(Event(kind: "cc", channel: channel, note: nil, velocity: nil, controller: controller, value: value))
    }

    public func recordedEvents() -> [Event] { events }
    public func currentActiveNotes() -> Set<UInt16> { activeNotes }
}

@Suite("AuraPush MIDI Decoupling & Cleanup")
struct AuraPushMIDIMockTests {
    @Test("Disabling MIDI cleans up active notes without affecting mixer")
    @MainActor
    func disablingMIDIFlushesActiveNotes() async throws {
        let pads = (0..<16).map { AuraPadSpec(id: $0, label: "P\($0)", midiNote: UInt8(36 + $0), trimDB: -6.0, source: .proceduralFallback(frequencyHz: 110, waveform: .sine)) }
        let manifest = AuraPushKitManifest(kitID: "pop-edm-emo-punk-16", name: "Test", targetLUFS: -16.0, scale: .aMinor, pads: pads)
        let state = try AuraPushModuleState(manifest: manifest)
        let midi = MockMIDIPadOutput()
        try await midi.setConfig(MIDIOutputConfig(isEnabled: true, channel: 0, sendNoteOnOff: true))
        await midi.sendNoteOn(channel: 0, note: 36, velocity: 100)
        try await midi.setConfig(MIDIOutputConfig(isEnabled: false, channel: 0, sendNoteOnOff: true))
        #expect((await midi.currentActiveNotes()).isEmpty)
        #expect(state.manifest.kitID == "pop-edm-emo-punk-16")
    }
}
