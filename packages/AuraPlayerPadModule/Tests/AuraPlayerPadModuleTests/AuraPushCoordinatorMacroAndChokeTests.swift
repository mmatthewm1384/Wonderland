import Foundation
import Testing
@testable import AuraPlayerPadModule

private actor MacroSpyMixer: MonoPadMixerRouting {
    private(set) var macros: [MacroStripState] = []
    func loadKit(_ manifest: AuraPushKitManifest) async -> [Int: Bool] { [:] }
    func reconnectMonoBus(sampleRate: Double, macros: MacroStripState) async throws { self.macros.append(macros) }
    func triggerPad(id: Int, velocity: UInt8, trimDB: Double, chokeGroup: PadChokeGroup) async {}
    func releasePad(id: Int) async {}
    func updateMacros(_ macros: MacroStripState) async { self.macros.append(macros) }
}

private actor CCMidiSpy: MIDIPadOutput {
    private(set) var ccs: [(UInt8, UInt8, UInt8)] = []
    func setConfig(_ config: MIDIOutputConfig) async throws {}
    func sendNoteOn(channel: UInt8, note: UInt8, velocity: UInt8) async {}
    func sendNoteOff(channel: UInt8, note: UInt8) async {}
    func sendCC(channel: UInt8, controller: UInt8, value: UInt8) async { ccs.append((channel, controller, value)) }
}

@Suite("AuraPushCoordinator CC Macros & Choke Groups")
struct AuraPushCoordinatorMacroAndChokeTests {
    @Test("Macro updates emit CC 74/71 and keep mono enforced")
    @MainActor
    func macroUpdatesEmitCC74And71() async throws {
        let pads = (0..<16).map { AuraPadSpec(id: $0, label: "P\($0)", midiNote: UInt8(36 + $0), trimDB: -6.0, chokeGroup: $0 < 2 ? .group(1) : .none, source: .proceduralFallback(frequencyHz: 110, waveform: .sine)) }
        let manifest = AuraPushKitManifest(kitID: "pop-edm-emo-punk-16", name: "Kit", targetLUFS: -16.0, scale: .aMinor, pads: pads)
        let state = try AuraPushModuleState(manifest: manifest)
        let mixer = MacroSpyMixer()
        let midi = CCMidiSpy()
        let coordinator = AuraPushCoordinator(state: state, mixer: mixer, midi: midi)
        await coordinator.handle(.updateMIDIConfig(MIDIOutputConfig(isEnabled: true, channel: 4, sendNoteOnOff: false, sendMacrosAsCC: true)))
        await coordinator.handle(.updateMacros(MacroStripState(filterCutoffNorm: 1.4, driveNorm: -0.2, masterGainDB: -2.0, enforceMonoOutput: false)))
        #expect(state.macros.enforceMonoOutput == true)
        #expect((await midi.ccs).count == 2)
    }
}
