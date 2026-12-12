import Foundation
import AVFoundation
import Combine

// >>> wonderland-soundboard-preset-bank-type >>>
public enum SoundboardPresetBank: String, CaseIterable, Identifiable, Sendable {
    case sirensNovelty = "Sirens & Novelty"
    case songBeatTempo = "Beat & Tempo Inject"
    case subSpatialTexture = "Sub & Spatial"
    case chokeStutter = "200 BPM Choke"
    case blankRecord = "Blank Record Bank"

    nonisolated public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .sirensNovelty:
            return "Longer swept sirens, warble alarms, laser drops, and novelty FX (1.2s-2.2s)"
        case .songBeatTempo:
            return "Short rhythmic groove hits and tempo-cue accents to drive or slow a beat in your head"
        case .subSpatialTexture:
            return "Deep sub-bass pulses and stereo/ITD spatial beds for headphones"
        case .chokeStutter:
            return "Crisp fast-cut hits with choke groups so overlapping pads stop cleanly"
        case .blankRecord:
            return "All blank slots—tap Record on any pad to capture your own sound"
        }
    }
}
// <<< wonderland-soundboard-preset-bank-type <<<

@MainActor


public final class AuraAudioEngine: ObservableObject {
    public let engine = AVAudioEngine()
    public let playerNode = AVAudioPlayerNode()
    public let dspController: AuraDSPController

    @Published public var isPlaying = false

    public var activeRecordingPadID: Int? {
        dspController.recordingPadID
    }

    public var playbackRate: Float {
        get { dspController.playbackRate }
        set {
            objectWillChange.send()
            dspController.playbackRate = newValue
        }
    }

    public var pitchShiftCents: Float {
        get { dspController.pitchCents }
        set {
            objectWillChange.send()
            dspController.pitchCents = newValue
        }
    }

    public init(vaultDirectory: URL? = nil) {
        let resolvedVault = vaultDirectory ?? Self.defaultVaultDirectory()
        self.dspController = AuraDSPController(vaultDirectory: resolvedVault)
        configureEngine()
    }

    private static func defaultVaultDirectory() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let vault = docs.appendingPathComponent("AuraVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
        return vault
    }

    private func configureEngine() {
        engine.attach(playerNode)
        let outputFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        do {
            try engine.connectNode(playerNode, to: engine.mainMixerNode, format: outputFormat)
        } catch {
            print("AuraAudioEngine connectNode failed: \(error.localizedDescription)")
        }
        if outputFormat.sampleRate > 0, outputFormat.channelCount > 0 {
            dspController.attach(to: engine, format: outputFormat)
        }
    }

    public func startIfNeeded() throws {
        if !engine.isRunning {
            try engine.start()
        }
    }

    private func convertBuffer(_ inputBuffer: AVAudioPCMBuffer, to targetFormat: AVAudioFormat) throws -> AVAudioPCMBuffer {
     let sourceFormat = inputBuffer.format
     if sourceFormat == targetFormat {
         return inputBuffer
     }
     guard let converter = AVAudioConverter(from: sourceFormat, to: targetFormat) else {
         throw NSError(
             domain: "AuraAudioEngine",
             code: -10867,
             userInfo: [NSLocalizedDescriptionKey: "Unable to create AVAudioConverter from \(sourceFormat) to \(targetFormat)"]
         )
     }
     let ratio = targetFormat.sampleRate / max(1.0, sourceFormat.sampleRate)
     let capacity = max(AVAudioFrameCount(1), AVAudioFrameCount(Double(inputBuffer.frameLength) * ratio) + 32)
     guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
         throw NSError(
             domain: "AuraAudioEngine",
             code: -10867,
             userInfo: [NSLocalizedDescriptionKey: "Unable to allocate converted PCM buffer"]
         )
     }
     var consumed = false
     var conversionError: NSError?
     let status = converter.convert(to: outputBuffer, error: &conversionError) { _, outStatus in
         if consumed {
             outStatus.pointee = .noDataNow
             return nil
         }
         consumed = true
         outStatus.pointee = .haveData
         return inputBuffer
     }
     if let conversionError {
         throw conversionError
     }
     if status == .error {
         throw NSError(
             domain: "AuraAudioEngine",
             code: -10867,
             userInfo: [NSLocalizedDescriptionKey: "AVAudioConverter returned error status"]
         )
     }
     return outputBuffer
 }

 public func play(fileURL: URL) throws {
     let file = try AVAudioFile(forReading: fileURL)
     let frameCount = AVAudioFrameCount(file.length)
     guard frameCount > 0,
           let rawBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
         return
     }
     try file.read(into: rawBuffer)

     if engine.mainMixerNode.engine == nil {
         configureEngine()
     }
     try startIfNeeded()
     engine.prepare()

     let nodeFormat = playerNode.outputFormat(forBus: 0)
     guard playerNode.engine === engine, nodeFormat.sampleRate > 0, nodeFormat.channelCount > 0 else {
         return
     }

     let playbackBuffer = try convertBuffer(rawBuffer, to: nodeFormat)
     playerNode.stop()
     playerNode.scheduleBuffer(playbackBuffer, at: nil) { [weak self] in
         let target = self
         Task { @MainActor in
             target?.isPlaying = false
         }
     }
     try playerNode.playAudio(at: nil)
     isPlaying = true
 }

    public func pause() {
        playerNode.pause()
        isPlaying = false
    }

    public func resume() throws {
        try startIfNeeded()
        try playerNode.playAudio(at: nil)
        isPlaying = true
    }

    public func stop() {
        playerNode.stop()
        isPlaying = false
    }

    public func triggerPad(id: Int) {
        if !engine.isRunning {
            try? startIfNeeded()
        }
        dspController.triggerPadSafe(id, engine: engine)
    }

    // >>> wonderland-soundboard-bank-engine >>>
public var activeSoundboardBank: SoundboardPresetBank {
    dspController.activePadBank
}

public func selectPadBank(_ bank: SoundboardPresetBank) {
    if !engine.isRunning {
        try? startIfNeeded()
    }
    dspController.selectPadBank(bank, engine: engine)
}
// <<< wonderland-soundboard-bank-engine <<<

    public func toggleMicrophoneRecording(for padID: Int) {
        do {
            if dspController.recordingPadID == padID {
                dspController.stopRecordingPad(engine: engine)
            } else {
                try dspController.startRecordingPad(padID, engine: engine)
            }
        } catch {
            print("AuraAudioEngine recording toggle failed for pad \(padID): \(error.localizedDescription)")
        }
    }

    public func vaultAudioFiles() -> [URL] {
        dspController.vaultAudioFiles()
    }

    public var activePresetID: String {
        dspController.activePresetID
    }

    public func applyPreset(_ preset: EQPreset) {
        objectWillChange.send()
        dspController.applyPreset(preset)
    }

    public func clearPad(id: Int) {
        objectWillChange.send()
        let mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        let format = (mixerFormat.sampleRate > 0 && mixerFormat.channelCount > 0)
            ? mixerFormat
            : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
        dspController.clearPad(id, format: format)
    }
}
