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

    private func normalizedConversionFormat(matching template: AVAudioFormat) -> AVAudioFormat? {
        let channels = max(1, template.channelCount)
        let sampleRate = template.sampleRate > 0 ? template.sampleRate : 48_000.0
        if let layout = template.channelLayout {
            return AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: sampleRate,
                interleaved: false,
                channelLayout: layout
            )
        }
        return AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: channels,
            interleaved: false
        )
    }

    private func convertBuffer(_ inputBuffer: AVAudioPCMBuffer, to targetFormat: AVAudioFormat) throws -> AVAudioPCMBuffer {
        let sourceFormat = inputBuffer.format
        guard inputBuffer.frameLength > 0,
              sourceFormat.sampleRate > 0,
              sourceFormat.channelCount > 0,
              targetFormat.sampleRate > 0,
              targetFormat.channelCount > 0 else {
            throw NSError(
                domain: "AuraAudioEngine",
                code: -10867,
                userInfo: [NSLocalizedDescriptionKey: "Invalid PCM buffer or target audio format for conversion"]
            )
        }

        if sourceFormat == targetFormat {
            return inputBuffer
        }

        guard let normalizedSourceFormat = normalizedConversionFormat(matching: sourceFormat),
              let normalizedTargetFormat = normalizedConversionFormat(matching: targetFormat) else {
            throw NSError(
                domain: "AuraAudioEngine",
                code: -10867,
                userInfo: [NSLocalizedDescriptionKey: "Unable to construct Float32 non-interleaved formats for conversion"]
            )
        }

        let workingInputBuffer: AVAudioPCMBuffer
        if sourceFormat == normalizedSourceFormat {
            workingInputBuffer = inputBuffer
        } else {
            guard let preConverter = AVAudioConverter(from: sourceFormat, to: normalizedSourceFormat) else {
                throw NSError(
                    domain: "AuraAudioEngine",
                    code: -10867,
                    userInfo: [NSLocalizedDescriptionKey: "Unable to create pre-converter from \(sourceFormat) to \(normalizedSourceFormat)"]
                )
            }
            let preRatio = normalizedSourceFormat.sampleRate / max(1.0, sourceFormat.sampleRate)
            let preCapacity = max(
                AVAudioFrameCount(1),
                AVAudioFrameCount((Double(inputBuffer.frameLength) * preRatio).rounded(.up)) + 32
            )
            guard let preOut = AVAudioPCMBuffer(pcmFormat: normalizedSourceFormat, frameCapacity: preCapacity) else {
                throw NSError(
                    domain: "AuraAudioEngine",
                    code: -10867,
                    userInfo: [NSLocalizedDescriptionKey: "Unable to allocate pre-converted PCM buffer"]
                )
            }
            var preConsumed = false
            var preError: NSError?
            let preStatus = preConverter.convert(to: preOut, error: &preError) { _, outStatus in
                if preConsumed {
                    outStatus.pointee = .noDataNow
                    return nil
                }
                preConsumed = true
                outStatus.pointee = .haveData
                return inputBuffer
            }
            if let preError {
                throw preError
            }
            guard preStatus != .error, preOut.frameLength > 0 else {
                throw NSError(
                    domain: "AuraAudioEngine",
                    code: -10867,
                    userInfo: [NSLocalizedDescriptionKey: "Pre-conversion failed with status \(preStatus.rawValue)"]
                )
            }
            workingInputBuffer = preOut
        }

        guard let converter = AVAudioConverter(from: normalizedSourceFormat, to: normalizedTargetFormat) else {
            throw NSError(
                domain: "AuraAudioEngine",
                code: -10867,
                userInfo: [NSLocalizedDescriptionKey: "Unable to create AVAudioConverter from \(normalizedSourceFormat) to \(normalizedTargetFormat)"]
            )
        }
        converter.sampleRateConverterQuality = .max

        let ratio = normalizedTargetFormat.sampleRate / max(1.0, normalizedSourceFormat.sampleRate)
        let capacity = max(
            AVAudioFrameCount(1),
            AVAudioFrameCount((Double(workingInputBuffer.frameLength) * ratio).rounded(.up)) + 32
        )
        guard let convertedNormalizedBuffer = AVAudioPCMBuffer(pcmFormat: normalizedTargetFormat, frameCapacity: capacity) else {
            throw NSError(
                domain: "AuraAudioEngine",
                code: -10867,
                userInfo: [NSLocalizedDescriptionKey: "Unable to allocate converted PCM buffer"]
            )
        }

        var consumed = false
        var conversionError: NSError?
        let status = converter.convert(to: convertedNormalizedBuffer, error: &conversionError) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return workingInputBuffer
        }

        if let conversionError {
            throw conversionError
        }
        guard status != .error else {
            throw NSError(
                domain: "AuraAudioEngine",
                code: -10867,
                userInfo: [NSLocalizedDescriptionKey: "AVAudioConverter returned error status"]
            )
        }

        if normalizedTargetFormat == targetFormat {
            return convertedNormalizedBuffer
        }

        guard let postConverter = AVAudioConverter(from: normalizedTargetFormat, to: targetFormat),
              let finalBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: max(1, convertedNormalizedBuffer.frameLength + 32)) else {
            return convertedNormalizedBuffer
        }
        var postConsumed = false
        var postError: NSError?
        let postStatus = postConverter.convert(to: finalBuffer, error: &postError) { _, outStatus in
            if postConsumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            postConsumed = true
            outStatus.pointee = .haveData
            return convertedNormalizedBuffer
        }
        if postError != nil || postStatus == .error || finalBuffer.frameLength == 0 {
            return convertedNormalizedBuffer
        }
        return finalBuffer
    }

    public func play(fileURL: URL) throws {
        let file = try AVAudioFile(forReading: fileURL)
        let frameCount = AVAudioFrameCount(file.length)
        guard frameCount > 0,
              let rawBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
            return
        }
        try file.read(into: rawBuffer)
        guard rawBuffer.frameLength > 0 else { return }

        if engine.mainMixerNode.engine == nil {
            configureEngine()
        }
        try startIfNeeded()
        engine.prepare()

        let mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        let nodeFormat = playerNode.outputFormat(forBus: 0)
        let effectiveTargetFormat: AVAudioFormat?
        if mixerFormat.sampleRate > 0, mixerFormat.channelCount > 0 {
            effectiveTargetFormat = mixerFormat
        } else if nodeFormat.sampleRate > 0, nodeFormat.channelCount > 0 {
            effectiveTargetFormat = nodeFormat
        } else {
            effectiveTargetFormat = AVAudioFormat(standardFormatWithSampleRate: 48_000.0, channels: 2)
        }

        guard playerNode.engine === engine, let targetFormat = effectiveTargetFormat else {
            return
        }

        if nodeFormat.sampleRate != targetFormat.sampleRate || nodeFormat.channelCount != targetFormat.channelCount {
            do {
                try engine.connectNode(playerNode, to: engine.mainMixerNode, format: targetFormat)
                if !engine.isRunning {
                    try engine.start()
                }
                engine.prepare()
            } catch {
                print("AuraAudioEngine reconnect warning: \(error.localizedDescription)")
            }
        }

        let playbackBuffer = try convertBuffer(rawBuffer, to: targetFormat)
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
