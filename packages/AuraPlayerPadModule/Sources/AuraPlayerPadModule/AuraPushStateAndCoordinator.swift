import Foundation
import AVFoundation

public struct PadRuntimeState: Identifiable, Hashable, Sendable {
    public let id: Int
    public var isPressed: Bool = false
    public var isArmedOrPlaying: Bool = false
    public var lastVelocity: UInt8 = 0
    public var usingProceduralFallback: Bool = false
    public var lastTriggerTimestamp: TimeInterval = 0
}

public struct MacroStripState: Hashable, Sendable {
    public var filterCutoffNorm: Float = 0.85
    public var driveNorm: Float = 0.0
    public var masterGainDB: Float = -1.5
    public var enforceMonoOutput: Bool = true
}

public struct MIDIOutputConfig: Hashable, Sendable {
    public var isEnabled: Bool = false
    public var channel: UInt8 = 0
    public var destinationName: String? = nil
    public var sendNoteOnOff: Bool = true
    public var sendMacrosAsCC: Bool = false
}

@MainActor
public final class AuraPushModuleState: ObservableObject {
    @Published public private(set) var manifest: AuraPushKitManifest
    @Published public var pads: [PadRuntimeState]
    @Published public var macros: MacroStripState
    @Published public var midiOutput: MIDIOutputConfig
    @Published public var selectedPadID: Int = 0
    @Published public var lastErrorDescription: String?

    public init(manifest: AuraPushKitManifest) throws {
        try manifest.validate()
        self.manifest = manifest
        let sorted = manifest.pads.sorted { $0.id < $1.id }
        self.pads = sorted.map { PadRuntimeState(id: $0.id) }
        self.macros = MacroStripState()
        self.midiOutput = MIDIOutputConfig()
    }

    public func applyManifest(_ next: AuraPushKitManifest) throws {
        try next.validate()
        manifest = next
        pads = next.pads.sorted { $0.id < $1.id }.map { PadRuntimeState(id: $0.id) }
        selectedPadID = min(max(selectedPadID, 0), AuraPushKitManifest.expectedPadCount - 1)
        lastErrorDescription = nil
    }
}

public protocol MonoPadMixerRouting: Actor {
    func loadKit(_ manifest: AuraPushKitManifest) async -> [Int: Bool]
    func reconnectMonoBus(sampleRate: Double, macros: MacroStripState) async throws
    func triggerPad(id: Int, velocity: UInt8, trimDB: Double, chokeGroup: PadChokeGroup) async
    func releasePad(id: Int) async
    func updateMacros(_ macros: MacroStripState) async
}

public protocol MIDIPadOutput: Sendable {
    func setConfig(_ config: MIDIOutputConfig) async throws
    func sendNoteOn(channel: UInt8, note: UInt8, velocity: UInt8) async
    func sendNoteOff(channel: UInt8, note: UInt8) async
    func sendCC(channel: UInt8, controller: UInt8, value: UInt8) async
}

public struct NoOpMIDIPadOutput: MIDIPadOutput {
    public init() {}
    public func setConfig(_ config: MIDIOutputConfig) async throws {}
    public func sendNoteOn(channel: UInt8, note: UInt8, velocity: UInt8) async {}
    public func sendNoteOff(channel: UInt8, note: UInt8) async {}
    public func sendCC(channel: UInt8, controller: UInt8, value: UInt8) async {}
}

public enum PadTriggerAction: Sendable {
    case press(padID: Int, velocity: UInt8, timestamp: TimeInterval)
    case release(padID: Int, timestamp: TimeInterval)
    case select(padID: Int)
    case updateMacros(MacroStripState)
    case updateMIDIConfig(MIDIOutputConfig)
}

@MainActor
public final class AuraPushCoordinator {
    private let state: AuraPushModuleState
    private let mixer: any MonoPadMixerRouting
    private let midi: any MIDIPadOutput

    public init(
        state: AuraPushModuleState,
        mixer: any MonoPadMixerRouting,
        midi: any MIDIPadOutput = NoOpMIDIPadOutput()
    ) {
        self.state = state
        self.mixer = mixer
        self.midi = midi
    }

    public func loadCurrentKit() async {
        let fallbackMap = await mixer.loadKit(state.manifest)
        for index in state.pads.indices {
            let padID = state.pads[index].id
            state.pads[index].usingProceduralFallback = fallbackMap[padID] ?? false
        }
        do {
            try await mixer.reconnectMonoBus(sampleRate: 48_000, macros: state.macros)
        } catch {
            state.lastErrorDescription = "Mono bus reconnect failed: \(error.localizedDescription)"
        }
    }

    public func handle(_ action: PadTriggerAction) async {
        switch action {
        case let .select(padID):
            guard (0..<AuraPushKitManifest.expectedPadCount).contains(padID) else { return }
            state.selectedPadID = padID

        case let .press(padID, velocity, timestamp):
            guard (0..<AuraPushKitManifest.expectedPadCount).contains(padID) else { return }
            let spec = state.manifest.pads[padID]
            state.selectedPadID = padID
            state.pads[padID].isPressed = true
            state.pads[padID].isArmedOrPlaying = true
            state.pads[padID].lastVelocity = velocity
            state.pads[padID].lastTriggerTimestamp = timestamp

            await mixer.triggerPad(
                id: padID,
                velocity: velocity,
                trimDB: spec.trimDB,
                chokeGroup: spec.chokeGroup
            )

            if state.midiOutput.isEnabled && state.midiOutput.sendNoteOnOff {
                await midi.sendNoteOn(
                    channel: state.midiOutput.channel,
                    note: spec.midiNote,
                    velocity: velocity
                )
            }

        case let .release(padID, _):
            guard (0..<AuraPushKitManifest.expectedPadCount).contains(padID) else { return }
            let spec = state.manifest.pads[padID]
            state.pads[padID].isPressed = false

            await mixer.releasePad(id: padID)

            if state.midiOutput.isEnabled && state.midiOutput.sendNoteOnOff {
                await midi.sendNoteOff(channel: state.midiOutput.channel, note: spec.midiNote)
            }

        case let .updateMacros(macros):
            var enforced = macros
            enforced.enforceMonoOutput = true
            state.macros = enforced
            await mixer.updateMacros(enforced)

            if state.midiOutput.isEnabled && state.midiOutput.sendMacrosAsCC {
                let cutoffCC = UInt8(max(0, min(127, Int((enforced.filterCutoffNorm * 127).rounded()))))
                let driveCC = UInt8(max(0, min(127, Int((enforced.driveNorm * 127).rounded()))))
                await midi.sendCC(channel: state.midiOutput.channel, controller: 74, value: cutoffCC)
                await midi.sendCC(channel: state.midiOutput.channel, controller: 71, value: driveCC)
            }

        case let .updateMIDIConfig(config):
            state.midiOutput = config
            do {
                try await midi.setConfig(config)
                state.lastErrorDescription = nil
            } catch {
                state.lastErrorDescription = "MIDI config failed: \(error.localizedDescription)"
            }
        }
    }
}
