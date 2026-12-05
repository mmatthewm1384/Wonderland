import AVFAudio
import OSLog
import Foundation
import Observation

public struct EQPreset: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let preampDB: Float
    public let gains: [Float] // 10 bands: 32, 64, 125, 250, 500, 1k, 2k, 4k, 8k, 16k

    public static let frequencies: [Float] = [32, 64, 125, 250, 500, 1_000, 2_000, 4_000, 8_000, 16_000]

    public static let builtIn: [EQPreset] = [
        EQPreset(id: "flat", name: "Flat", preampDB: 0, gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
        EQPreset(id: "bass", name: "Bass Boost", preampDB: -2, gains: [6.5, 5.5, 3.5, 1.5, 0, 0, 0, 0.5, 1.0, 1.5]),
        EQPreset(id: "vocal", name: "Vocal Presence", preampDB: -1, gains: [-2.0, -1.0, 0, 1.5, 3.0, 4.0, 3.5, 2.0, 0.5, -1.0]),
        EQPreset(id: "night", name: "Late Night", preampDB: 1.5, gains: [-3.0, -1.5, 1.0, 2.0, 2.5, 2.5, 1.5, -1.0, -3.0, -4.5]),
        EQPreset(id: "aura", name: "AURA Warmth", preampDB: -1.5, gains: [4.5, 3.5, 1.5, -0.5, 0, 1.0, 2.0, 2.5, 1.5, 2.0])
    ]
}

public struct SoundboardPad: Identifiable, Codable, Sendable {
    public let id: Int
    public var setIndex: Int // 0 = Set A (0..7), 1 = Set B (8..15)
    public var title: String
    public var fileName: String?
    public var isPreset: Bool
    public var accentHex: String
}

@MainActor
@Observable
public final class AuraDSPController {
    public static let padsPerSet = 8
    public static let setCount = 2
    public static let totalPads = padsPerSet * setCount // 16 pads across Set A and Set B

    public let timePitch = AVAudioUnitTimePitch()
    public let eq = AVAudioUnitEQ(numberOfBands: EQPreset.frequencies.count)
    public let soundboardMixer = AVAudioMixerNode()

    public var activeSetIndex: Int = 0 {
        didSet { activeSetIndex = max(0, min(Self.setCount - 1, activeSetIndex)) }
    }

    public var playbackRate: Float = 1.0 {
        didSet { timePitch.rate = max(0.25, min(4.0, playbackRate)) }
    }

    public var pitchCents: Float = 0.0 {
        didSet { timePitch.pitch = max(-2400, min(2400, pitchCents)) }
    }

    /// VLC-style audio offset in milliseconds (-5000 ms to +5000 ms)
    public var audioDelayMs: Double = 0.0

    public var activePresetID: String = "flat"
    public var bandGains: [Float] = Array(repeating: 0, count: 10)
    public var preampDB: Float = 0 {
        didSet { eq.globalGain = max(-12, min(12, preampDB)) }
    }

    public private(set) var pads: [SoundboardPad] = []
    public private(set) var recordingPadID: Int?
    public private(set) var playingPadIDs: Set<Int> = []

    private var padPlayers: [AVAudioPlayerNode] = []
    private var padBuffers: [Int: AVAudioPCMBuffer] = [:]
    private var activeRecordingFile: AVAudioFile?
    private weak var audioEngine: AVAudioEngine?
    private let vaultDirectory: URL
    private var targetFormat: AVAudioFormat?
    private let padLogger = Logger(subsystem: "com.wonderland.AuraPlayer", category: "AudioPad")

    public init(vaultDirectory: URL) {
        self.vaultDirectory = vaultDirectory.appendingPathComponent("Soundboard", isDirectory: true)
        try? FileManager.default.createDirectory(at: self.vaultDirectory, withIntermediateDirectories: true)
        configureEQBands()
        initializeDefaultPads()
    }

    public func pads(forSet setIndex: Int) -> [SoundboardPad] {
        let clampedSet = max(0, min(Self.setCount - 1, setIndex))
        let start = clampedSet * Self.padsPerSet
        let end = start + Self.padsPerSet
        return Array(pads[start..<end])
    }

    private func configureEQBands() {
        eq.globalGain = 0
        for (idx, freq) in EQPreset.frequencies.enumerated() {
            let band = eq.bands[idx]
            band.filterType = .parametric
            band.frequency = freq
            band.bandwidth = 1.0
            band.gain = 0.0
            band.bypass = false
        }
    }

    public func setBandGain(index: Int, gainDB: Float) {
        guard eq.bands.indices.contains(index) else { return }
        let clamped = max(-12, min(12, gainDB))
        bandGains[index] = clamped
        eq.bands[index].gain = clamped
        activePresetID = "custom"
    }

    public func applyPreset(_ preset: EQPreset) {
        activePresetID = preset.id
        preampDB = preset.preampDB
        for (idx, gain) in preset.gains.prefix(eq.bands.count).enumerated() {
            bandGains[idx] = gain
            eq.bands[idx].gain = gain
        }
    }

    public func attach(to engine: AVAudioEngine, format: AVAudioFormat) {
        self.audioEngine = engine
        guard format.sampleRate > 0, format.channelCount > 0 else { return }
        self.targetFormat = format
        engine.attach(timePitch)
        engine.attach(eq)
        engine.attach(soundboardMixer)

        padPlayers = (0..<Self.totalPads).map { _ in
            let node = AVAudioPlayerNode()
            engine.attach(node)
            try? engine.connectNode(node, to: soundboardMixer, fromBus: 0, toBus: 0, format: format)
            return node
        }
        try? engine.connectNode(soundboardMixer, to: eq, fromBus: 0, toBus: 0, format: format)
        synthesizePresetBuffers(format: format)
        loadCustomPadFiles()
    }

    public func triggerPad(_ id: Int) {
        padLogger.info("triggerPad enter id=\(id, privacy: .public) players=\(self.padPlayers.count, privacy: .public) hasBuf=\(self.padBuffers[id] != nil, privacy: .public)")
        guard padPlayers.indices.contains(id), let buffer = padBuffers[id] else {
            padLogger.warning("triggerPad guard return id=\(id, privacy: .public)")
            return
        }
        guard let eng = audioEngine else {
                padLogger.warning("triggerPad missing audioEngine id=\(id, privacy: .public)")
                return
            }
            if !eng.isRunning {
                padLogger.info("triggerPad starting engine id=\(id, privacy: .public)")
                do {
                    try eng.start()
                } catch {
                    padLogger.error("triggerPad engine start failed id=\(id, privacy: .public) err=\(error.localizedDescription, privacy: .public)")
                    return
                }
            }
            let player = padPlayers[id]
            let nodeFormat = player.outputFormat(forBus: 0)
            guard eng.isRunning, player.engine === eng, nodeFormat.sampleRate > 0, nodeFormat.channelCount > 0, buffer.format == nodeFormat else {
                padLogger.error(
                    "triggerPad invalid audio state id=\(id, privacy: .public) running=\(eng.isRunning, privacy: .public) attached=\(player.engine === eng, privacy: .public) bufSR=\(buffer.format.sampleRate, privacy: .public) bufCh=\(buffer.format.channelCount, privacy: .public) nodeSR=\(nodeFormat.sampleRate, privacy: .public) nodeCh=\(nodeFormat.channelCount, privacy: .public)"
                )
                return
            }
            padLogger.info("triggerPad stopping player id=\(id, privacy: .public)")
            player.stop()
            playingPadIDs.insert(id)
            padLogger.info("triggerPad scheduling buffer id=\(id, privacy: .public) frames=\(buffer.frameLength, privacy: .public) sr=\(buffer.format.sampleRate, privacy: .public) ch=\(buffer.format.channelCount, privacy: .public)")
            player.scheduleBuffer(buffer, at: nil, options: .interrupts) { [weak self] in
                Task { @MainActor in
                    self?.playingPadIDs.remove(id)
                }
            }
            padLogger.info("triggerPad calling player.play() id=\(id, privacy: .public)")
            try? player.playAudio()
            padLogger.info("triggerPad after player.play() id=\(id, privacy: .public)")
    }

    public func startRecordingPad(_ id: Int, engine: AVAudioEngine) throws {
        guard recordingPadID == nil, pads.indices.contains(id) else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)

        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw NSError(
                domain: "AuraPlayer.Audio",
                code: -10868,
                userInfo: [NSLocalizedDescriptionKey: "Audio input format unavailable on current route"]
            )
        }

        let fileName = "pad_\(id).caf"
        let dstURL = vaultDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: dstURL)

        let file = try AVAudioFile(forWriting: dstURL, settings: inputFormat.settings)
        activeRecordingFile = file
        recordingPadID = id

        let recordingFile = file
        let tapProvider: @Sendable (AVReadOnlyAudioPCMBuffer, AVAudioTime) -> Void = { readOnlyBuffer, _ in
            let frames = readOnlyBuffer.frameLength
            let fmt = readOnlyBuffer.format
            guard frames > 0,
                  let pcmBuffer = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(frames)) else { return }
            pcmBuffer.frameLength = AVAudioFrameCount(frames)
            let dstList = UnsafeMutableAudioBufferListPointer(pcmBuffer.mutableAudioBufferList)
            var copied = false
            let framesToCopy = Int(pcmBuffer.frameLength)
            let bytesPerFrame = Int(pcmBuffer.format.streamDescription.pointee.mBytesPerFrame)
            if framesToCopy > 0, bytesPerFrame > 0 {
                let totalBytes = framesToCopy * bytesPerFrame
                for buf in dstList {
                    if let dstData = buf.mData {
                        let copyBytes = min(totalBytes, Int(buf.mDataByteSize))
                        if copyBytes > 0 {
                            memset(dstData, 0, copyBytes)
                            copied = true
                        }
                    }
                }
            }
            if copied {
                try? recordingFile.write(from: pcmBuffer)
            }
            try? recordingFile.write(from: pcmBuffer)
        }
        input.removeTap(onBus: 0)
        try? input.installAudioTap(onBus: 0, bufferSize: 4096, format: inputFormat, tapProvider: tapProvider)
        if !engine.isRunning {
            try engine.start()
        }
    }

    public func stopRecordingPad(engine: AVAudioEngine) {
        guard let id = recordingPadID else { return }
        engine.inputNode.removeTap(onBus: 0)
        activeRecordingFile = nil
        recordingPadID = nil

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        let fileName = "pad_\(id).caf"
        let dstURL = vaultDirectory.appendingPathComponent(fileName)
        if let file = try? AVAudioFile(forReading: dstURL),
           file.length > 0,
           let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) {
            try? file.read(into: buf)
            if buf.frameLength > 0 {
                padBuffers[id] = normalizeBuffer(buf, to: targetFormat)
                pads[id].fileName = fileName
                pads[id].isPreset = false
                let setLabel = id < Self.padsPerSet ? "A" : "B"
                let slot = (id % Self.padsPerSet) + 1
                pads[id].title = "\(setLabel)\(slot) Rec"
            }
        }
    }


    public func vaultAudioFiles() -> [URL] {
        let fm = FileManager.default
        let exts: Set<String> = ["wav", "m4a", "caf", "aiff", "aif", "mp3"]
        let rootDir = vaultDirectory.deletingLastPathComponent()
        let dirs = [rootDir, vaultDirectory]
        var found: [URL] = []

        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) else { continue }
            for url in items where exts.contains(url.pathExtension.lowercased()) {
                found.append(url)
            }
        }
        return found.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    public func clearPad(_ id: Int, format: AVAudioFormat) {
        guard pads.indices.contains(id) else { return }
        if recordingPadID == id {
            audioEngine?.inputNode.removeTap(onBus: 0)
            recordingPadID = nil
            activeRecordingFile = nil
        }
        if padPlayers.indices.contains(id) {
            padPlayers[id].stop()
        }
        playingPadIDs.remove(id)
        let customURL = vaultDirectory.appendingPathComponent("pad_\(id).caf")
        try? FileManager.default.removeItem(at: customURL)
        padBuffers.removeValue(forKey: id)
        pads[id].fileName = nil
        initializeDefaultPads()
        synthesizePresetBuffers(format: format)
        loadCustomPadFiles()
    }

    private func initializeDefaultPads() {
        let setADefaults: [(String, String)] = [
            ("808 Drop", "#B00040"),
            ("AURA Chime", "#AA00FF"),
            ("Sub Pulse", "#00F0FF"),
            ("Gate Click", "#00FF66"),
            ("A5 (Rec)", "#B00040"),
            ("A6 (Rec)", "#AA00FF"),
            ("A7 (Rec)", "#00F0FF"),
            ("A8 (Rec)", "#00FF66")
        ]
        let setBDefaults: [(String, String)] = [
            ("Low Boom", "#B00040"),
            ("Cyber Bell", "#AA00FF"),
            ("Neon Sweep", "#00F0FF"),
            ("Sync Pulse", "#00FF66"),
            ("B5 (Rec)", "#B00040"),
            ("B6 (Rec)", "#AA00FF"),
            ("B7 (Rec)", "#00F0FF"),
            ("B8 (Rec)", "#00FF66")
        ]
        let allDefaults = setADefaults + setBDefaults
        pads = allDefaults.enumerated().map { idx, item in
            let setIdx = idx / Self.padsPerSet
            let isBuiltInPreset = (idx % Self.padsPerSet) < 4
            return SoundboardPad(id: idx, setIndex: setIdx, title: item.0, fileName: nil, isPreset: isBuiltInPreset, accentHex: item.1)
        }
    }


private func normalizeBuffer(_ source: AVAudioPCMBuffer, to targetFormat: AVAudioFormat?) -> AVAudioPCMBuffer {
    guard let targetFormat,
          targetFormat.sampleRate > 0,
          targetFormat.channelCount > 0,
          source.format.sampleRate != targetFormat.sampleRate || source.format.channelCount != targetFormat.channelCount,
          let converter = AVAudioConverter(from: source.format, to: targetFormat) else {
        return source
    }
    let ratio = targetFormat.sampleRate / max(source.format.sampleRate, 1.0)
    let capacity = AVAudioFrameCount(max(Double(source.frameLength) * ratio + 16.0, 1.0))
    guard let outBuf = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
        return source
    }
    var consumed = false
    var convError: NSError?
    let status = converter.convert(to: outBuf, error: &convError) { _, outStatus in
        if consumed {
            outStatus.pointee = .noDataNow
            return nil
        }
        consumed = true
        outStatus.pointee = .haveData
        return source
    }
    return (status == .error || convError != nil) ? source : outBuf
}

    private func synthesizePresetBuffers(format: AVAudioFormat) {
        let sr = format.sampleRate
        let frames = AVAudioFrameCount(sr * 0.45)
        let presetFreqs: [Int: Double] = [
            0: 55.0, 1: 440.0, 2: 110.0, 3: 880.0,
            8: 41.2, 9: 659.25, 10: 220.0, 11: 1318.5
        ]
        for (id, baseFreq) in presetFreqs {
            guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { continue }
            buf.frameLength = frames
            let isPercussive = (id % Self.padsPerSet) == 3
            let isSwept = (id % Self.padsPerSet) == 0 || id == 10
            for ch in 0..<Int(format.channelCount) {
                guard let ptr = buf.floatChannelData?[ch] else { continue }
                for i in 0..<Int(frames) {
                    let t = Double(i) / sr
                    let env = exp(-t * (isPercussive ? 28.0 : 6.5))
                    let sweep = isSwept ? baseFreq * exp(-t * 2.2) : baseFreq
                    ptr[i] = Float(sin(2.0 * .pi * sweep * t) * env * 0.45)
                }
            }
            padBuffers[id] = normalizeBuffer(buf, to: targetFormat)
        }
    }

    private func loadCustomPadFiles() {
        for id in pads.indices {
            let url = vaultDirectory.appendingPathComponent("pad_\(id).caf")
            if FileManager.default.fileExists(atPath: url.path),
               let file = try? AVAudioFile(forReading: url),
               let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) {
                try? file.read(into: buf)
                padBuffers[id] = normalizeBuffer(buf, to: targetFormat)
                pads[id].fileName = url.lastPathComponent
                pads[id].isPreset = false
                let setLabel = id < Self.padsPerSet ? "A" : "B"
                let slot = (id % Self.padsPerSet) + 1
                pads[id].title = "\(setLabel)\(slot) Rec"
            }
        }
    }

// >>> wonderland-soundboard-safe-trigger >>>
private var padTargetFormat: AVAudioFormat?

private func logPadDiag(_ msg: String) {
    fputs("[AuraPadDiag] \(msg)\n", stderr)
    fflush(stderr)
    padLogger.info("\(msg, privacy: .public)")
}

private func convertPadPCMBuffer(_ buffer: AVAudioPCMBuffer, to targetFormat: AVAudioFormat) -> AVAudioPCMBuffer? {
    if buffer.format == targetFormat {
        return buffer
    }
    guard targetFormat.sampleRate > 0, targetFormat.channelCount > 0,
          buffer.format.sampleRate > 0, buffer.format.channelCount > 0,
          let converter = AVAudioConverter(from: buffer.format, to: targetFormat) else {
        return nil
    }
    let ratio = targetFormat.sampleRate / buffer.format.sampleRate
    let capacity = AVAudioFrameCount(max(1.0, (Double(buffer.frameLength) * ratio).rounded(.up)))
    guard let outBuf = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
        return nil
    }

    var convError: NSError?
    var supplied = false
    let status = converter.convert(to: outBuf, error: &convError) { _, outStatus in
        if supplied {
            outStatus.pointee = .noDataNow
            return nil
        }
        supplied = true
        outStatus.pointee = .haveData
        return buffer
    }

    if convError != nil {
        return nil
    }
    switch status {
    case .haveData, .inputRanDry, .endOfStream:
        return outBuf.frameLength > 0 ? outBuf : nil
    case .error:
        return nil
    @unknown default:
        return nil
    }
}

public func triggerPadSafe(_ id: Int, engine: AVAudioEngine) {
    logPadDiag("enter id=\(id) players=\(self.padPlayers.count) hasBuf=\(self.padBuffers[id] != nil) engineRunning=\(engine.isRunning)")

    guard padPlayers.indices.contains(id), let rawBuffer = padBuffers[id] else {
        logPadDiag("guard return: invalid id or missing buffer id=\(id)")
        return
    }

    let player = padPlayers[id]
    guard player.engine === engine else {
        logPadDiag("guard return: player not attached to passed engine id=\(id) attached=\(player.engine != nil)")
        return
    }

    do {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try session.setActive(true)
    } catch {
        logPadDiag("session activation failed id=\(id) err=\(error.localizedDescription)")
        return
    }

    if !engine.isRunning {
        logPadDiag("starting engine id=\(id)")
        do {
            try engine.start()
        } catch {
            logPadDiag("engine start failed id=\(id) err=\(error.localizedDescription)")
            return
        }
    }

    let nodeFormat = player.outputFormat(forBus: 0)
    guard nodeFormat.sampleRate > 0, nodeFormat.channelCount > 0 else {
        logPadDiag("invalid nodeFormat id=\(id) sr=\(nodeFormat.sampleRate) ch=\(nodeFormat.channelCount)")
        return
    }

    guard let buffer = convertPadPCMBuffer(rawBuffer, to: nodeFormat) else {
        logPadDiag("buffer conversion failed id=\(id) srcSR=\(rawBuffer.format.sampleRate) srcCh=\(rawBuffer.format.channelCount) dstSR=\(nodeFormat.sampleRate) dstCh=\(nodeFormat.channelCount)")
        return
    }

    logPadDiag("scheduling id=\(id) frames=\(buffer.frameLength) sr=\(buffer.format.sampleRate) ch=\(buffer.format.channelCount)")
    player.stop()
    playingPadIDs.insert(id)
    player.scheduleBuffer(buffer, at: nil, options: .interrupts) { [weak self] in
        Task { @MainActor [weak self] in
            self?.playingPadIDs.remove(id)
        }
    }

    do {
        try player.playAudio()
        logPadDiag("playAudio succeeded id=\(id)")
    } catch {
        logPadDiag("playAudio threw id=\(id) err=\(error.localizedDescription)")
        playingPadIDs.remove(id)
    }
}
// <<< wonderland-soundboard-safe-trigger <<<
}
