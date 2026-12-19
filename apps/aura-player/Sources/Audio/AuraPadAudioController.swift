import AVFoundation
import Foundation

@MainActor
final class AuraPadAudioController: ObservableObject {
    private let engine = AVAudioEngine()
    private let eq = AVAudioUnitEQ(numberOfBands: 1)
    private var players: [Int: AVAudioPlayerNode] = [:]
    private var buffers: [Int: AVAudioPCMBuffer] = [:]

    @Published var isEngineRunning = false
    @Published var masterVolume: Float = 0.72 {
        didSet { engine.mainMixerNode.outputVolume = masterVolume }
    }
    @Published var filterNormalized: Double = 0.65 {
        didSet { updateFilterCutoff() }
    }

    private let fileNames: [String] = [
        "pad_01_kick", "pad_02_snare", "pad_03_clap", "pad_04_rim",
        "pad_05_hat_closed", "pad_06_hat_open", "pad_07_crash", "pad_08_riser",
        "pad_09_sub_a1", "pad_10_bass_c2", "pad_11_chord_am", "pad_12_chord_f",
        "pad_13_chord_g", "pad_14_chord_c", "pad_15_pluck_e5", "pad_16_downlifter"
    ]

    private let chokeGroups: [Int: String] = [
        0: "drums", 1: "drums", 2: "drums", 3: "drums",
        4: "hats",  5: "hats",
        6: "cymbals",
        7: "fx",    15: "fx",
        8: "bass",  9: "bass",
        10: "chords", 11: "chords", 12: "chords", 13: "chords",
        14: "lead"
    ]

    init() {
        configureSessionAndEngine()
        loadAllBuffers()
    }

    private func configureSessionAndEngine() {
    #if os(iOS)
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    try? session.setPreferredSampleRate(44100)
    try? session.setActive(true)
    #endif

    let band = eq.bands[0]
    band.filterType = .lowPass
    band.bypass = false
    updateFilterCutoff()

    engine.attach(eq)
    engine.connect(eq, to: engine.mainMixerNode, format: nil)
    engine.mainMixerNode.outputVolume = masterVolume

    for i in 0..<16 {
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: eq, format: nil)
        players[i] = node
    }

    engine.prepare()

    do {
        try engine.start()
        isEngineRunning = true
    } catch {
        print("[AuraPadAudio] Engine failed to start: \(error)")
    }
}

    private func updateFilterCutoff() {
        let minHz = 250.0
        let maxHz = 18000.0
        let freq = minHz * pow(maxHz / minHz, filterNormalized)
        eq.bands[0].frequency = Float(freq)
    }

    private func loadAllBuffers() {
        let fallbackFormat = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        for (idx, name) in fileNames.enumerated() {
            let targetFormat = players[idx]?.outputFormat(forBus: 0) ?? fallbackFormat
            if let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Pads/Prod16")
                ?? Bundle.main.url(forResource: name, withExtension: "wav"),
               let file = try? AVAudioFile(forReading: url),
               let converted = convertAudioFile(file, to: targetFormat) {
                buffers[idx] = converted
            } else {
                buffers[idx] = makeFallbackTone(freq: 180 + Double(idx) * 45, format: targetFormat)
            }
        }
    }

    private func convertAudioFile(_ file: AVAudioFile, to targetFormat: AVAudioFormat) -> AVAudioPCMBuffer? {
        let srcFormat = file.processingFormat
        let totalFrames = AVAudioFrameCount(file.length)
        guard totalFrames > 0 else { return nil }

        let srcBuffer = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: totalFrames)
        guard let srcBuffer else { return nil }
        do {
            try file.read(into: srcBuffer)
        } catch {
            return nil
        }

        if srcFormat == targetFormat {
            return srcBuffer
        }

        guard let converter = AVAudioConverter(from: srcFormat, to: targetFormat) else {
            return nil
        }

        let ratio = targetFormat.sampleRate / srcFormat.sampleRate
        let outCapacity = max(1, AVAudioFrameCount((Double(totalFrames) * ratio).rounded(.up)))
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outCapacity) else {
            return nil
        }

        var consumed = false
        var convError: NSError?
        let status = converter.convert(to: outBuffer, error: &convError) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return srcBuffer
        }

        guard status != .error, convError == nil, outBuffer.frameLength > 0 else {
            return nil
        }
        return outBuffer
    }

    private func makeFallbackTone(freq: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate > 0 ? format.sampleRate : 44100
        let channels = Int(max(1, format.channelCount))
        let frames = AVAudioFrameCount(sr * 0.35)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Double(i) / sr
            let sample = Float(sin(2.0 * .pi * freq * t) * exp(-6.0 * t) * 0.5)
            for ch in 0..<channels {
                buffer.floatChannelData?[ch][i] = sample
            }
        }
        return buffer
    }

    func triggerProductionPad(_ index: Int) {
        if let group = chokeGroups[index] {
            for (otherIdx, otherGroup) in chokeGroups where otherGroup == group && otherIdx != index {
                players[otherIdx]?.stop()
            }
        }
        triggerPad(index)
    }

    func triggerPad(_ index: Int) {
        guard let buffer = buffers[index], buffer.frameLength > 0 else { return }

        var player = players[index]
        if player == nil || player?.engine !== engine {
            let node = player ?? AVAudioPlayerNode()
            if node.engine == nil {
                engine.attach(node)
            }
            let fmt = buffer.format
            engine.disconnectNodeInput(eq)
            engine.connect(node, to: eq, format: fmt)
            engine.connect(eq, to: engine.mainMixerNode, format: nil)
            players[index] = node
            player = node
        }

        guard let activePlayer = player else { return }

        let outFormat = activePlayer.outputFormat(forBus: 0)
        guard outFormat.channelCount == buffer.format.channelCount else {
            print("[AuraPadAudio] Skip pad \(index): channel mismatch out=\(outFormat.channelCount) buf=\(buffer.format.channelCount)")
            return
        }

        if !engine.isRunning {
            engine.prepare()
            do {
                try engine.start()
                isEngineRunning = true
            } catch {
                print("[AuraPadAudio] Engine restart failed: \(error)")
                return
            }
        }

        activePlayer.stop()
        activePlayer.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        activePlayer.play()
    }

    func stopAll() {
        for player in players.values {
            player.stop()
        }
    }
}
