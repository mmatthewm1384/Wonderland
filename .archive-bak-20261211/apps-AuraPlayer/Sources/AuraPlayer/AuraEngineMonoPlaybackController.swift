import AVFoundation
import Foundation

@MainActor
public final class AuraEngineMonoPlaybackController {
    public let engine = AVAudioEngine()
    public let playerNode = AVAudioPlayerNode()
    public var crossfeed = BinauralCrossfeedDSP()
    private var isConfigured = false

    public init() {
        setupEngineIfNeeded()
    }

    private func setupEngineIfNeeded() {
        guard !isConfigured else { return }
        engine.attach(playerNode)

        let mixer = engine.mainMixerNode
        let outFormat = mixer.outputFormat(forBus: 0)
        let sampleRate = outFormat.sampleRate > 0 ? outFormat.sampleRate : 44_100
        let monoFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) ?? outFormat

        engine.connect(playerNode, to: mixer, format: monoFormat)

        let tapBufferSize: AVAudioFrameCount = 1024
        mixer.installTap(onBus: 0, bufferSize: tapBufferSize, format: outFormat) { [weak self] pcmBuffer, _ in
            guard let self else { return }
            guard pcmBuffer.frameLength > 0 else { return }
            self.crossfeed.processInPlace(buffer: pcmBuffer)
        }

        isConfigured = true
    }

    public func play(fileURL: URL) throws {
        setupEngineIfNeeded()
        let audioFile = try AVAudioFile(forReading: fileURL)
        guard audioFile.length > 0 else {
            throw NSError(domain: "AuraPlayer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Empty audio file"])
        }

        if !engine.isRunning {
            try engine.start()
        }

        playerNode.stop()
        playerNode.scheduleFile(audioFile, at: nil, completionHandler: nil)
        playerNode.play()
    }

    public func triggerPadSafe(pads: [URL], index: Int, diag: inout [String]) {
        guard pads.indices.contains(index) else {
            diag.append("AuraPadDiag: out-of-bounds index=\(index) count=\(pads.count)")
            return
        }
        let url = pads[index]
        guard FileManager.default.fileExists(atPath: url.path) else {
            diag.append("AuraPadDiag: missing file at index=\(index) path=\(url.path)")
            return
        }
        do {
            try play(fileURL: url)
            diag.append("AuraPadDiag: ok index=\(index) file=\(url.lastPathComponent)")
        } catch {
            diag.append("AuraPadDiag: play error index=\(index) err=\(error.localizedDescription)")
        }
    }

    public func stop() {
        playerNode.stop()
        if engine.isRunning {
            engine.mainMixerNode.removeTap(onBus: 0)
            engine.stop()
            isConfigured = false
        }
    }
}
