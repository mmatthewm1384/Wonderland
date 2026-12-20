import Foundation
import AVFoundation
import AuraPlayerPadModule

@MainActor
public final class AuraPushSessionHost: ObservableObject {
    public let state: AuraPushModuleState
    public let coordinator: AuraPushCoordinator
    private let midiOutput: CoreMIDIPadOutput
    private var hasLoadedKit = false

    public init(
        manifest: AuraPushKitManifest,
        bridge: AuraPadMixerBridge,
        midiOutput: CoreMIDIPadOutput = CoreMIDIPadOutput()
    ) throws {
        let moduleState = try AuraPushModuleState(manifest: manifest)
        self.state = moduleState
        self.midiOutput = midiOutput
        self.coordinator = AuraPushCoordinator(
            state: moduleState,
            mixer: bridge,
            midi: midiOutput
        )
    }

    public func startIfNeeded() async {
        guard !hasLoadedKit else { return }
        hasLoadedKit = true
        await coordinator.loadCurrentKit()
    }

    public func flushMIDIOnTeardown() async {
        var disabled = state.midiOutput
        disabled.isEnabled = false
        await coordinator.handle(.updateMIDIConfig(disabled))
    }
}
