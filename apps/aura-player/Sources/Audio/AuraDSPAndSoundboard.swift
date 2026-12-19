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
    private var customRecordedBuffers: [Int: AVAudioPCMBuffer] = [:]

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
        attachSixteenPadPlayersIfNeeded(to: engine)
        selectPadBank(activePadBank, engine: engine)
        self.audioEngine = engine
        guard format.sampleRate > 0, format.channelCount > 0 else { return }
        self.targetFormat = format
        engine.attach(timePitch)
        engine.attach(eq)
        engine.attach(soundboardMixer)
        let mixFmt = engine.mainMixerNode.inputFormat(forBus: 0)
        let connectFmt = (mixFmt.sampleRate > 0 && mixFmt.channelCount > 0)
            ? mixFmt
            : (format.sampleRate > 0 && format.channelCount > 0 ? format : AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
        if padPlayers.count < Self.totalPads {
            padPlayers.append(contentsOf: (padPlayers.count..<Self.totalPads).map { _ in AVAudioPlayerNode() })
        }
        for idx in 0..<Self.totalPads {
            let p = padPlayers[idx]
            if p.engine !== engine {
                if let prev = p.engine { prev.detach(p) }
                engine.attach(p)
            }
            if engine.outputConnectionPoints(for: p, outputBus: 0).isEmpty {
                _ = startPlayerIfConnected(p, on: engine, format: connectFmt)
            }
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
        scheduleTapFlashClear(for: id)
            padLogger.info("triggerPad scheduling buffer id=\(id, privacy: .public) frames=\(buffer.frameLength, privacy: .public) sr=\(buffer.format.sampleRate, privacy: .public) ch=\(buffer.format.channelCount, privacy: .public)")
        player.scheduleBuffer(buffer, at: nil, options: .interrupts) { [weak self] in
                Task { @MainActor in
                    self?.playingPadIDs.remove(id)
                }
            }
            guard let attachedEngine = player.engine else {
            padLogger.error("triggerPad skipped disconnected player id=\(id, privacy: .public)")
            return
        }
        if !attachedEngine.isRunning {
            attachedEngine.prepare()
            try? attachedEngine.start()
        }
        let hasOutputRoute = player.engine.map { eng in
                !eng.outputConnectionPoints(for: player, outputBus: 0).isEmpty
            } ?? false
            if !hasOutputRoute {
                padLogger.error("triggerPad no output connection points id=\(id, privacy: .public) eng=\(player.engine != nil, privacy: .public)")
                return
            }
            padLogger.info("triggerPad calling player.play() id=\(id, privacy: .public)")
            do {
            guard player.engine != nil else {
            logPadDiag("playAudio skipped disconnected id=\(id)")
            return
        }
        try player.playAudio()
        } catch {
            padLogger.error("playAudio failed id=\(id, privacy: .public) err=\(error.localizedDescription, privacy: .public)")
        }
            padLogger.info("triggerPad after player.play() id=\(id, privacy: .public)")
    }

    public func startRecordingPad(_ id: Int, engine: AVAudioEngine) throws {
        guard recordingPadID == nil, pads.indices.contains(id) else { return }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try session.setActive(true)
        #endif

        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        let resolvedInputFormat: AVAudioFormat? = {
        if inputFormat.sampleRate > 0 && inputFormat.channelCount > 0 { return inputFormat }
        let outFmt = engine.inputNode.outputFormat(forBus: 0)
        if outFmt.sampleRate > 0 && outFmt.channelCount > 0 { return outFmt }
        return AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)
    }()
    guard let inputFormat = resolvedInputFormat, inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw NSError(
                domain: "AuraPlayer.Audio",
                code: -10868,
                userInfo: [NSLocalizedDescriptionKey: "Audio input format unavailable on current route"]
            )
        }

        let fileName = "pad_\(id).caf"
        let dstURL = vaultDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: dstURL)

        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw NSError(
                domain: "AuraPlayer.Audio",
                code: -10868,
                userInfo: [NSLocalizedDescriptionKey: "Invalid recording inputFormat"]
            )
        }
        let file = try AVAudioFile(forWriting: dstURL, settings: inputFormat.settings)
        activeRecordingFile = file
        recordingPadID = id

        let recordingFile = file
        let tapProvider: @Sendable (AVReadOnlyAudioPCMBuffer, AVAudioTime) -> Void = { readOnlyBuffer, _ in
          let rawFrames = Int(readOnlyBuffer.frameLength)
          let fmt = readOnlyBuffer.format
          guard rawFrames > 0, fmt.sampleRate > 0, fmt.channelCount > 0 else { return }
          let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("aura_tap_\(UUID().uuidString).caf")
          defer { try? FileManager.default.removeItem(at: tmpURL) }
          do {
            let writer = try AVAudioFile(forWriting: tmpURL, settings: fmt.settings)
            try writer.write(from: readOnlyBuffer)
            let reader = try AVAudioFile(forReading: tmpURL)
            let count = AVAudioFrameCount(reader.length)
            guard count > 0,
                  let pcmBuffer = AVAudioPCMBuffer(pcmFormat: reader.processingFormat, frameCapacity: count) else { return }
            try reader.read(into: pcmBuffer)
            if pcmBuffer.frameLength > 0 {
              try? recordingFile.write(from: pcmBuffer)
            }
          } catch {
            return
          }
        }

        input.removeTap(onBus: 0)
        try? input.installAudioTap(onBus: 0, bufferSize: 4096, format: inputFormat, tapProvider: tapProvider)
        if !engine.isRunning {
            try engine.start()
        }
    }

    public func stopRecordingPad(engine: AVAudioEngine) {
        guard let id = recordingPadID else { return }
        defer { if let buf = padBuffers[id], buf.frameLength > 0 { customRecordedBuffers[id] = buf } }
        engine.inputNode.removeTap(onBus: 0)
        activeRecordingFile = nil
        recordingPadID = nil

        #if os(iOS)
     try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
     #endif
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

// >>> wonderland-soundboard-banks >>>
// >>> wonderland-pad-labels >>>
private static let sirenLabels = [
    "Air Raid Sweep", "Warble Alarm", "Laser Drop", "Space Boing",
    "UFO Dive", "Beacon Pulse", "Arcade Rise", "Distress Horn",
    "Sirens B1 Sweep", "Sirens B2 Warble", "Sirens B3 Zap", "Sirens B4 Bounce",
    "Sirens B5 Dive", "Sirens B6 Pulse", "Sirens B7 Coin", "Sirens B8 Wail"
]

private static let tempoLabels = [
    "Kick Anchor", "Tempo Tick", "16th Snap", "Half-Time Thud",
    "Backbeat Rim", "Triplet Click", "Groove Stab", "Turn Bell",
    "Beat B1 Kick", "Beat B2 Tick", "Beat B3 Snap", "Beat B4 Thud",
    "Beat B5 Rim", "Beat B6 Click", "Beat B7 Stab", "Beat B8 Bell"
]

private static let spatialLabels = [
    "Sub A1 (55Hz)", "Sub A2 (62Hz)", "Sub A3 (73Hz)", "Sub A4 (82Hz)",
    "Spatial A5 (98Hz)", "Spatial A6 (110Hz)", "Spatial A7 (123Hz)", "Spatial A8 (147Hz)",
    "Drift B1", "Drift B2", "Drift B3", "Drift B4",
    "Drift B5", "Drift B6", "Drift B7", "Drift B8"
]

private static let chokeLabels = [
    "Choke Kick 1", "Closed Hat A", "Open Hat A", "Bass Cut 1",
    "Choke Rim 2", "Closed Hat B", "Open Hat B", "Bass Cut 2",
    "Stutter B1", "Hat Cut B2", "Hat Open B3", "Bass Cut B4",
    "Stutter B5", "Hat Cut B6", "Hat Open B7", "Bass Cut B8"
]

public func padDisplayTitle(for padID: Int, bank: SoundboardPresetBank? = nil) -> String {
    let activeBank = bank ?? activePadBank
    let idx = max(0, min(15, padID))
    let slotName = idx < 8 ? "A\(idx + 1)" : "B\(idx - 7)"
    switch activeBank {
    case .blankRecord:
        return "Blank \(slotName)"
    case .sirensNovelty:
        return Self.sirenLabels[idx]
    case .songBeatTempo:
        return Self.tempoLabels[idx]
    case .subSpatialTexture:
        return Self.spatialLabels[idx]
    case .chokeStutter:
        return Self.chokeLabels[idx]
    }
}
// <<< wonderland-pad-labels <<<

    public var activePadBank: SoundboardPresetBank = .sirensNovelty

private func padChokeGroup(for padID: Int, bank: SoundboardPresetBank) -> Int? {
    guard bank == .chokeStutter || bank == .songBeatTempo else { return nil }
    switch padID % 4 {
    case 1, 2:
        return 1
    case 0, 3:
        return 2
    default:
        return nil
    }
}

private func makeToneBuffer(
    sampleRate: Double,
    channels: AVAudioChannelCount,
    duration: Double,
    renderSample: (Int, Double) -> Float
) -> AVAudioPCMBuffer? {
    let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels)
    guard let format else { return nil }
    let frameCount = max(1, AVAudioFrameCount(sampleRate * duration))
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
          let data = buffer.floatChannelData else { return nil }
    buffer.frameLength = frameCount
    let chCount = Int(channels)
    for i in 0..<Int(frameCount) {
        let t = Double(i) / sampleRate
        let base = renderSample(i, t)
        for c in 0..<chCount {
            let panScale: Float = (chCount > 1 && c == 1) ? 0.90 : 1.0
            data[c][i] = max(-1.0, min(1.0, base * panScale))
        }
    }
    return buffer
}

    private func ensureNonSilentBuffer(_ buffer: AVAudioPCMBuffer?, padID: Int, format: AVAudioFormat) -> AVAudioPCMBuffer? {
    if let buf = buffer, buf.frameLength > 0, let chData = buf.floatChannelData {
        let chCount = Int(buf.format.channelCount)
        let frames = Int(buf.frameLength)
        var maxVal: Float = 0
        for c in 0..<chCount {
            let ptr = chData[c]
            let step = max(1, frames / 256)
            var i = 0
            while i < frames {
                let v = abs(ptr[i])
                if v > maxVal { maxVal = v }
                i += step
            }
        }
        if maxVal > 0.0001 {
            return buf
        }
    }
    let sr = format.sampleRate > 0 ? format.sampleRate : 44100.0
    let ch = format.channelCount > 0 ? format.channelCount : 2
    let freq = 220.0 + Double(padID % 16) * 45.0
    return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.25) { _, t in
        Float(sin(2.0 * .pi * freq * t)) * Float(exp(-t * 8.0)) * 0.65
    }
}

        private func startPlayerIfConnected(_ player: AVAudioPlayerNode, on engine: AVAudioEngine, format: AVAudioFormat) -> Bool {
    let safeFmt = (format.sampleRate > 0 && format.channelCount > 0)
        ? format
        : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
    if player.engine !== engine {
        if let existingEngine = player.engine {
            existingEngine.detach(player)
        }
        engine.attach(player)
    }
    do {
        try engine.connectNode(player, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: safeFmt)
    } catch {
        padLogger.error("connectNode failed [line537]: \(error.localizedDescription, privacy: .public)")
        return false
    }
    engine.prepare()
    guard player.engine === engine else {
        return false
    }
    if !engine.isRunning {
        do {
            try engine.start()
        } catch {
            return false
        }
    }
    return true
}

    private func ensureAudiblePadBuffer(_ buffer: AVAudioPCMBuffer?, padID: Int, format: AVAudioFormat) -> AVAudioPCMBuffer? {
    let targetFmt = (format.sampleRate > 0 && format.channelCount > 0)
        ? format
        : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
    if let buf = buffer, buf.frameLength > 0, let chData = buf.floatChannelData {
        let frames = Int(buf.frameLength)
        let chCount = Int(buf.format.channelCount)
        var peak: Float = 0
        for c in 0..<chCount {
            let ptr = chData[c]
            let step = max(1, frames / 512)
            var i = 0
            while i < frames {
                let v = abs(ptr[i])
                if v > peak { peak = v }
                i += step
            }
        }
        if peak > 0.0005 {
            return buf
        }
    }
    let sr = targetFmt.sampleRate
    let ch = targetFmt.channelCount
    let totalFrames = AVAudioFrameCount(sr * 0.25)
    guard totalFrames > 0, let outBuf = AVAudioPCMBuffer(pcmFormat: targetFmt, frameCapacity: totalFrames) else {
        return buffer
    }
    outBuf.frameLength = totalFrames
    let freq = 220.0 + Double(padID % 16) * 35.0
    let chCount = Int(ch)
    if let chData = outBuf.floatChannelData {
        for f in 0..<Int(totalFrames) {
            let t = Double(f) / sr
            let env = Float(exp(-t * 9.0)) * 0.6
            let sample = Float(sin(2.0 * .pi * freq * t)) * env
            for c in 0..<chCount {
                chData[c][f] = sample
            }
        }
    }
    return outBuf
}

    private func buildPresetBuffer(for padID: Int, bank: SoundboardPresetBank, format: AVAudioFormat) -> AVAudioPCMBuffer? {
    let sr = format.sampleRate > 0 ? format.sampleRate : 44100.0
    let ch = format.channelCount > 0 ? format.channelCount : 2
    let slot = max(0, min(15, padID)) % 8

    switch bank {
    case .blankRecord:
        return nil

    case .sirensNovelty:
        switch slot {
        case 0: // Long rising-falling air-raid/synth siren (1.8s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 1.8) { _, t in
                let sweep = 0.5 - 0.5 * cos(.pi * min(1.0, t / 0.9))
                let upDown = t < 0.9 ? sweep : (1.0 - 0.5 * (1.0 - cos(.pi * min(1.0, (t - 0.9) / 0.9))))
                let freq = 340.0 + upDown * 680.0
                let env = Float(min(1.0, t / 0.04) * min(1.0, (1.8 - t) / 0.12))
                return Float(sin(2.0 * .pi * freq * t)) * env * 0.72
            }
        case 1: // Fast dual-tone warble siren (1.4s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 1.4) { _, t in
                let lfo = 0.5 + 0.5 * sin(2.0 * .pi * 7.5 * t)
                let freq = 520.0 + lfo * 460.0
                let env = Float(min(1.0, t / 0.02) * exp(-t * 0.65))
                return Float(sin(2.0 * .pi * freq * t)) * env * 0.68
            }
        case 2: // Sci-fi laser zap + long tail (1.25s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 1.25) { _, t in
                let pitch = 1650.0 * exp(-t * 4.2) + 110.0
                let env = Float(exp(-t * 2.4))
                let fm = 0.25 * sin(2.0 * .pi * 38.0 * t)
                return Float(sin(2.0 * .pi * pitch * t + fm)) * env * 0.75
            }
        case 3: // Novelty space bounce / boing (1.5s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 1.5) { _, t in
                let bounceFreq = 180.0 + abs(sin(2.0 * .pi * 4.2 * t)) * 540.0 * exp(-t * 1.1)
                let env = Float(exp(-t * 1.4))
                return Float(sin(2.0 * .pi * bounceFreq * t)) * env * 0.70
            }
        case 4: // Long descending UFO dive (2.0s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 2.0) { _, t in
                let freq = 920.0 * pow(0.18, t / 2.0) + 75.0
                let vibrato = 1.0 + 0.04 * sin(2.0 * .pi * 11.0 * t)
                let env = Float(min(1.0, t / 0.03) * (1.0 - 0.85 * (t / 2.0)))
                return Float(sin(2.0 * .pi * freq * vibrato * t)) * env * 0.72
            }
        case 5: // Pulsed alarm beacon (1.6s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 1.6) { _, t in
                let pulse = sin(2.0 * .pi * 3.5 * t) > 0 ? 1.0 : 0.08
                let tone = sin(2.0 * .pi * 784.0 * t) + 0.4 * sin(2.0 * .pi * 1174.66 * t)
                return Float(tone * pulse) * Float(exp(-t * 0.7)) * 0.62
            }
        case 6: // Novelty retro game coin/power sweep (1.15s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 1.15) { _, t in
                let step = floor(t * 14.0)
                let freq = 440.0 + step * 95.0
                let sq = sin(2.0 * .pi * freq * t) >= 0 ? 0.65 : -0.65
                return Float(sq) * Float(exp(-t * 2.1)) * 0.65
            }
        default: // Long wailing distress horn (2.1s)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 2.1) { _, t in
                let waveBend = sin(2.0 * .pi * 1.4 * t) * 140.0
                let freq = 480.0 + waveBend
                let env = Float(min(1.0, t / 0.05) * exp(-t * 0.55))
                return Float(sin(2.0 * .pi * freq * t)) * env * 0.70
            }
        }

    case .songBeatTempo:
        // Short groove/tempo cues (0.09s - 0.17s) to lock onto or nudge an internal song pulse
        switch slot {
        case 0: // Tight kick thump (downbeat anchor)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.15) { _, t in
                let f = 145.0 * exp(-t * 24.0) + 58.0
                return Float(sin(2.0 * .pi * f * t)) * Float(exp(-t * 18.0)) * 0.85
            }
        case 1: // Crisp tempo tick (nudge/push beat)
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.08) { _, t in
                return Float(sin(2.0 * .pi * 2200.0 * t)) * Float(exp(-t * 85.0)) * 0.65
            }
        case 2: // Double-time 16th-feel snap
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.09) { i, t in
                let h = sin(Double(i) * 41.23 + 9.1) * 19283.45
                let n = (h - floor(h)) * 2.0 - 1.0
                return Float(n) * Float(exp(-t * 65.0)) * 0.65
            }
        case 3: // Half-time / slow-down low thud
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.22) { _, t in
                let f = 92.0 * exp(-t * 10.0) + 46.0
                return Float(sin(2.0 * .pi * f * t)) * Float(exp(-t * 9.5)) * 0.82
            }
        case 4: // Backbeat rim crack
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.11) { _, t in
                let env = Float(exp(-t * 48.0))
                let s = sin(2.0 * .pi * 1240.0 * t) + 0.6 * sin(2.0 * .pi * 2480.0 * t)
                return Float(s) * env * 0.72
            }
        case 5: // Swing/triplet pickup click
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.085) { _, t in
                return Float(sin(2.0 * .pi * 1680.0 * t)) * Float(exp(-t * 75.0)) * 0.62
            }
        case 6: // Syncopated bass stab
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.14) { _, t in
                let s = sin(2.0 * .pi * 110.0 * t) + 0.45 * sin(2.0 * .pi * 220.0 * t)
                return Float(s) * Float(exp(-t * 22.0)) * 0.75
            }
        default: // Turnaround accent bell
            return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.16) { _, t in
                return Float(sin(2.0 * .pi * 880.0 * t)) * Float(exp(-t * 20.0)) * 0.65
            }
        }

    case .subSpatialTexture:
        let notes = [55.0, 61.74, 73.42, 82.41, 98.0, 110.0, 123.47, 146.83]
        let f = notes[slot]
        return makeToneBuffer(sampleRate: sr, channels: max(2, ch), duration: 0.70) { i, t in
            let env = Float(min(1.0, t / 0.04) * exp(-t * 2.2))
            let detune = (i % 2 == 0) ? 0.996 : 1.004
            return Float(sin(2.0 * .pi * f * detune * t)) * env * 0.76
        }

    case .chokeStutter:
        let freqs = [65.41, 1600.0, 2400.0, 98.0, 220.0, 1950.0, 2800.0, 130.81]
        let decays = [16.0, 65.0, 35.0, 18.0, 24.0, 70.0, 40.0, 16.0]
        let f = freqs[slot]
        let d = decays[slot]
        return makeToneBuffer(sampleRate: sr, channels: ch, duration: 0.16) { _, t in
            let wave = slot % 2 == 0 ? sin(2.0 * .pi * f * t) : (sin(2.0 * .pi * f * t) >= 0 ? 0.7 : -0.7)
            return Float(wave) * Float(exp(-t * d)) * 0.75
        }
    }
}

    func hasPadBuffer(for id: Int) -> Bool {
    guard let buf = padBuffers[id] else { return false }
    return buf.frameLength > 0
}

    public func selectPadBank(_ bank: SoundboardPresetBank, engine: AVAudioEngine) {
        attachSixteenPadPlayersIfNeeded(to: engine)
    activePadBank = bank
    if bank == .blankRecord {
    for id in padBuffers.keys {
        if id < padPlayers.count {
            padPlayers[id].stop()
        }
    }
    padBuffers = customRecordedBuffers
    playingPadIDs.removeAll()
    logPadDiag("selected bank=\(bank.rawValue) (all pads blank for custom recording)")
    return
}

let rawOutFmt = engine.mainMixerNode.outputFormat(forBus: 0)
let targetFmt = (rawOutFmt.sampleRate > 0 && rawOutFmt.channelCount > 0)
    ? rawOutFmt
    : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
let totalSlots = max(16, padPlayers.count)
for id in 0..<totalSlots {
    let candidate = buildPresetBuffer(for: id, bank: bank, format: targetFmt)
        ?? makeToneBuffer(sampleRate: targetFmt.sampleRate, channels: targetFmt.channelCount, duration: 0.45) { _, t in
            let freq = 220.0 + Double(id % 16) * 45.0
            return Float(sin(2.0 * .pi * freq * t)) * Float(exp(-t * 5.0)) * 0.65
        }
    if let buf = ensureNonSilentBuffer(
        ensureAudiblePadBuffer(candidate, padID: id, format: targetFmt),
        padID: id,
        format: targetFmt
    ) {
        padBuffers[id] = buf
    }
}
logPadDiag("selected bank=\(bank.rawValue) populatedPads=\(padBuffers.count)")
}
// <<< wonderland-soundboard-banks <<<

// >>> wonderland-soundboard-safe-trigger >>>
private var padTargetFormat: AVAudioFormat?

private func logPadDiag(_ msg: String) {
    fputs("[AuraPadDiag] \(msg)\n", stderr)
    fflush(stderr)
    padLogger.info("\(msg, privacy: .public)")
}

private func measurePeakAmplitude(_ buffer: AVAudioPCMBuffer) -> Float {
    guard let chData = buffer.floatChannelData else { return -1.0 }
    let frames = Int(buffer.frameLength)
    let channels = Int(buffer.format.channelCount)
    var peak: Float = 0.0
    for c in 0..<channels {
        let ptr = chData[c]
        for i in 0..<frames {
            let v = abs(ptr[i])
            if v > peak { peak = v }
        }
    }
    return peak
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

private func ensurePadConnected(_ id: Int, engine: AVAudioEngine, preferredFormat: AVAudioFormat?) {
    guard padPlayers.indices.contains(id) else { return }
    let player = padPlayers[id]
    if player.engine !== engine {
        if player.engine != nil {
            engine.detach(player)
        }
        engine.attach(player)
    }
    let outFmt = player.outputFormat(forBus: 0)
    let mixFmt = engine.mainMixerNode.inputFormat(forBus: 0)
    let resolvedFmt: AVAudioFormat?
    if let pref = preferredFormat, pref.sampleRate > 0, pref.channelCount > 0 {
        resolvedFmt = pref
    } else if mixFmt.sampleRate > 0, mixFmt.channelCount > 0 {
        resolvedFmt = mixFmt
    } else if outFmt.sampleRate > 0, outFmt.channelCount > 0 {
        resolvedFmt = outFmt
    } else {
        resolvedFmt = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)
    }
    guard let targetFmt = resolvedFmt else { return }
    let conns = engine.outputConnectionPoints(for: player, outputBus: 0)
    let needsReconnect = conns.isEmpty || conns.contains { conn in
        guard let node = conn.node else { return true }
        let busFmt = node.inputFormat(forBus: conn.bus)
        return busFmt.sampleRate != targetFmt.sampleRate || busFmt.channelCount != targetFmt.channelCount
    }
    if needsReconnect {
        do {
            try engine.connectNode(player, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: targetFmt)
            engine.prepare()
            if !engine.isRunning {
                try? engine.start()
            }
        } catch {
            padLogger.error("ensurePadConnected failed id=\(id, privacy: .public) err=\(error.localizedDescription, privacy: .public)")
        }
    }
}

private func scheduleTapFlashClear(for id: Int) {
    Task { @MainActor [weak self] in
        try? await Task.sleep(nanoseconds: 160_000_000)
        self?.playingPadIDs.remove(id)
    }
}

    private func ensureSixteenPadSlots(engine: AVAudioEngine) {
    while padPlayers.count < 16 {
        let p = AVAudioPlayerNode()
        engine.attach(p)
        let fmt = engine.mainMixerNode.inputFormat(forBus: 0)
        let connectFmt = fmt.sampleRate > 0 && fmt.channelCount > 0
            ? fmt
            : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
        do {
            try engine.connectNode(p, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: connectFmt)
        } catch {
            padLogger.error("connectNode failed [line851]: \(error.localizedDescription, privacy: .public)")
        }
        padPlayers.append(p)
    }
    for idx in 0..<16 {
        let p = padPlayers[idx]
        if p.engine !== engine {
            if p.engine != nil { engine.detach(p) }
            engine.attach(p)
            let fmt = engine.mainMixerNode.inputFormat(forBus: 0)
            let connectFmt = fmt.sampleRate > 0 && fmt.channelCount > 0
                ? fmt
                : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
            do {
                try engine.connectNode(p, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: connectFmt)
            } catch {
                padLogger.error("connectNode failed [line863]: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}

public func recordOrStopBlankPad(_ id: Int, engine: AVAudioEngine) {
    guard (0..<16).contains(id) else { return }
    ensureSixteenPadSlots(engine: engine)
    if recordingPadID == id {
        stopRecordingPad(engine: engine)
        logPadDiag("stopped recording on pad id=\(id) hasBuf=\(padBuffers[id] != nil)")
        return
    }
    do {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        #endif
        try startRecordingPad(id, engine: engine)
        logPadDiag("started recording on blank pad id=\(id)")
    } catch {
        logPadDiag("record start failed id=\(id) err=\(error.localizedDescription)")
    }
}

    private func attachSixteenPadPlayersIfNeeded(to engine: AVAudioEngine) {
    let mixerFormat = engine.mainMixerNode.inputFormat(forBus: 0)
    let format = (mixerFormat.sampleRate > 0 && mixerFormat.channelCount > 0)
        ? mixerFormat
        : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
    while padPlayers.count < 16 {
        padPlayers.append(AVAudioPlayerNode())
    }
    for i in 0..<16 {
        let player = padPlayers[i]
        if player.engine !== engine {
            if let currentEngine = player.engine {
                currentEngine.detach(player)
            }
            engine.attach(player)
            do {
                try engine.connectNode(player, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: format)
            } catch {
                padLogger.error("connectNode failed [line902]: \(error.localizedDescription, privacy: .public)")
            }
            logPadDiag("connected player id=\(i) -> mainMixerNode sr=\(format.sampleRate) ch=\(format.channelCount)")
                engine.prepare()
        }
    }
}

    public func triggerPadSafe(_ id: Int, engine: AVAudioEngine) {
        attachSixteenPadPlayersIfNeeded(to: engine)
        while padPlayers.count < 16 {
        let p = AVAudioPlayerNode()
        padPlayers.append(p)
    }
    
    guard padPlayers.indices.contains(id) else {
        logPadDiag("guard return: pad id out of range id=\(id)")
        return
    }
    let fallbackFmt = engine.mainMixerNode.outputFormat(forBus: 0).sampleRate > 0 && engine.mainMixerNode.outputFormat(forBus: 0).channelCount > 0
        ? engine.mainMixerNode.outputFormat(forBus: 0)
        : (AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!)
    let existing = padBuffers[id]
    let resolvedBuffer: AVAudioPCMBuffer
    if let buf = existing, buf.frameLength > 0, measurePeakAmplitude(buf) > 0.0001 {
        resolvedBuffer = buf
    } else if activePadBank != .blankRecord,
              let built = ensureNonSilentBuffer(
                  ensureAudiblePadBuffer(
                      buildPresetBuffer(for: id, bank: activePadBank, format: fallbackFmt)
                          ?? makeToneBuffer(sampleRate: fallbackFmt.sampleRate, channels: fallbackFmt.channelCount, duration: 0.45) { _, t in
                              let freq = 240.0 + Double(id % 16) * 45.0
                              return Float(sin(2.0 * .pi * freq * t)) * Float(exp(-t * 5.0)) * 0.65
                          },
                      padID: id,
                      format: fallbackFmt
                  ),
                  padID: id,
                  format: fallbackFmt
              ) {
        padBuffers[id] = built
        resolvedBuffer = built
        logPadDiag("synthesized fallback buffer on trigger id=\(id) frames=\(built.frameLength)")
    } else {
        logPadDiag("guard return: missing or empty buffer id=\(id)")
        return
    }
    let rawBuffer = resolvedBuffer

    let player = padPlayers[id]
    if player.engine !== engine {
        if player.engine == nil {
            engine.attach(player)
            logPadDiag("attached detached player id=\(id) to active engine")
        } else {
            logPadDiag("guard return: player attached to different engine id=\(id)")
            return
        }
    }

    let outConns = engine.outputConnectionPoints(for: player, outputBus: 0)
    if outConns.isEmpty {
        let mixerFormat = engine.mainMixerNode.inputFormat(forBus: 0)
        let connectFormat = mixerFormat.sampleRate > 0 && mixerFormat.channelCount > 0 ? mixerFormat : rawBuffer.format
        do {
            try engine.connectNode(player, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: connectFormat)
        } catch {
            padLogger.error("connectNode failed [line965]: \(error.localizedDescription, privacy: .public)")
        }
        logPadDiag("connected player id=\(id) -> mainMixerNode sr=\(connectFormat.sampleRate) ch=\(connectFormat.channelCount)")
    }

    do {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)
        let outputs = session.currentRoute.outputs.map { "\($0.portType.rawValue):\($0.portName)" }.joined(separator: ",")
        logPadDiag("session active id=\(id) route=[\(outputs)] outVol=\(session.outputVolume)")
        #else
        logPadDiag("session active id=\(id) platform=macOS")
        #endif
    } catch {
        logPadDiag("session error id=\(id) err=\(error.localizedDescription)")
        return
    }

    if !engine.isRunning {
        do {
            _ = engine.mainMixerNode
            try engine.start()
        } catch {
            logPadDiag("engine start failed id=\(id) err=\(error.localizedDescription)")
            return
        }
    }

    if player.volume <= 0.001 { player.volume = 1.0 }
    if engine.mainMixerNode.outputVolume <= 0.001 { engine.mainMixerNode.outputVolume = 1.0 }

    let nodeFormat = player.outputFormat(forBus: 0)
    guard nodeFormat.sampleRate > 0, nodeFormat.channelCount > 0,
          let buffer = convertPadPCMBuffer(rawBuffer, to: nodeFormat) else {
        logPadDiag("format/conversion failed id=\(id)")
        return
    }

    let peak = measurePeakAmplitude(buffer)
    logPadDiag("playing id=\(id) frames=\(buffer.frameLength) peakAmp=\(peak) playerVol=\(player.volume) mixerVol=\(engine.mainMixerNode.outputVolume)")

    if let groupID = padChokeGroup(for: id, bank: activePadBank) {
        for otherID in padPlayers.indices where otherID != id {
            if padChokeGroup(for: otherID, bank: activePadBank) == groupID {
                padPlayers[otherID].stop()
            }
        }
    }
    player.stop()
    playingPadIDs.insert(id)
    player.scheduleBuffer(buffer, at: nil, options: .interrupts) { [weak self] in
        Task { @MainActor [weak self] in
            self?.playingPadIDs.remove(id)
        }
    }

    do {
        ensurePadConnected(id, engine: engine, preferredFormat: nodeFormat)
    let activePlayer = padPlayers.indices.contains(id) ? padPlayers[id] : player
    guard activePlayer.engine === engine,
          !engine.outputConnectionPoints(for: activePlayer, outputBus: 0).isEmpty else {
        logPadDiag("playAudio skipped disconnected id=\(id) engMatch=\(activePlayer.engine === engine)")
        return
    }
    try activePlayer.playAudio()
        logPadDiag("playAudio ok id=\(id) isPlaying=\(player.isPlaying)")
    } catch {
        logPadDiag("playAudio threw id=\(id) err=\(error.localizedDescription)")
        playingPadIDs.remove(id)
    }
}
}
// <<< wonderland-soundboard-safe-trigger <<<

// >>> wonderland-arcade-rise-normalizer >>>
private func auraNormalizeBuffer(_ buffer: AVAudioPCMBuffer, targetPeak: Float = 0.75) {
guard let channelData = buffer.floatChannelData else { return }
let frames = Int(buffer.frameLength)
let channels = Int(buffer.format.channelCount)
guard frames > 0, channels > 0 else { return }

var maxPeak: Float = 0
for ch in 0..<channels {
    let ptr = channelData[ch]
    for i in 0..<frames {
        let v = abs(ptr[i])
        if v > maxPeak { maxPeak = v }
    }
}
guard maxPeak > 1e-6 else { return }
let scale = targetPeak / maxPeak
for ch in 0..<channels {
    let ptr = channelData[ch]
    for i in 0..<frames {
        ptr[i] = max(-0.98, min(0.98, ptr[i] * scale))
    }
}
}
// <<< wonderland-arcade-rise-normalizer <<<
