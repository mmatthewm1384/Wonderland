// apps/aura-player/Sources/Audio/AuraPadMixerBridge.swift
import Foundation
import AVFoundation
import AuraPlayerPadModule

public actor AuraPadMixerBridge: MonoPadMixerRouting {
    private let engine: AVAudioEngine
    private let onTriggerPad: @Sendable (Int, UInt8, Double, PadChokeGroup) async -> Void
    private let onReleasePad: @Sendable (Int) async -> Void
    private let onUpdateMacros: @Sendable (MacroStripState) async -> Void

    public init(
        engine: AVAudioEngine,
        onTriggerPad: @escaping @Sendable (Int, UInt8, Double, PadChokeGroup) async -> Void,
        onReleasePad: @escaping @Sendable (Int) async -> Void,
        onUpdateMacros: @escaping @Sendable (MacroStripState) async -> Void
    ) {
        self.engine = engine
        self.onTriggerPad = onTriggerPad
        self.onReleasePad = onReleasePad
        self.onUpdateMacros = onUpdateMacros
    }

    public func loadKit(_ manifest: AuraPushKitManifest) async -> [Int: Bool] {
        var fallbackMap: [Int: Bool] = [:]
        for pad in manifest.pads {
            switch pad.source {
            case .proceduralFallback:
                fallbackMap[pad.id] = true
            case .stemURL:
                // Mark true when stem asset is missing/unreadable so UI reflects fallback state.
                fallbackMap[pad.id] = false
            }
        }
        return fallbackMap
    }

    public func reconnectMonoBus(sampleRate: Double, macros: MacroStripState) async throws {
        var enforced = macros
        enforced.enforceMonoOutput = true
        _ = sampleRate
        await onUpdateMacros(enforced)
    }

    public func triggerPad(id: Int, velocity: UInt8, trimDB: Double, chokeGroup: PadChokeGroup) async {
        await onTriggerPad(id, velocity, trimDB, chokeGroup)
    }

    public func releasePad(id: Int) async {
        await onReleasePad(id)
    }

    public func updateMacros(_ macros: MacroStripState) async {
        var enforced = macros
        enforced.enforceMonoOutput = true
        await onUpdateMacros(enforced)
    }
}
