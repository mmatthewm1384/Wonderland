import Foundation
import AVFoundation

enum AuraPlaybackPipelineError: Error, LocalizedError {
    case unreadableProcessingFormat
    case playerNodeNotAttached
    case engineStartFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadableProcessingFormat:
            return "Unable to determine AVAudioFile processingFormat"
        case .playerNodeNotAttached:
            return "AVAudioPlayerNode is not attached to AVAudioEngine"
        case .engineStartFailed(let detail):
            return "AVAudioEngine failed to start: \(detail)"
        }
    }
}

final class AuraEngineMonoPlaybackController {
    private let validator: AuraSidecarV15Validator
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let monoMixer = AVAudioMixerNode()
    private var sharedConverter: AVAudioConverter?
    private var converterInputKey: String?

    init(validator: AuraSidecarV15Validator = AuraSidecarV15Validator()) {
        self.validator = validator
        configureGraph()
    }

    private func connectMonoBus(
        from source: AVAudioNode,
        to destination: AVAudioNode,
        format: AVAudioFormat?
    ) {
        if #available(iOS 27.0, *) {
            try? engine.connectNode(source, to: destination, fromBus: 0, toBus: 0, format: format)
        } else {
            engine.connect(source, to: destination, format: format)
        }
    }

    private func startPlaybackNode(_ node: AVAudioPlayerNode) {
        node.play()
    }

    private func configureGraph() {
        engine.attach(playerNode)
        engine.attach(monoMixer)

        let outputSR = engine.mainMixerNode.outputFormat(forBus: 0).sampleRate
        let activeSR = outputSR > 0 ? outputSR : 44_100.0
        let monoBusFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: activeSR,
            channels: 1,
            interleaved: false
        )

        connectMonoBus(from: playerNode, to: monoMixer, format: monoBusFormat)
        connectMonoBus(from: monoMixer, to: engine.mainMixerNode, format: monoBusFormat)
        monoMixer.outputVolume = 1.0
    }

    func playValidatedTrack(
        audioURL: URL,
        sidecarURL: URL,
        chunkSize: AVAudioFrameCount = 4_096
    ) throws {
        let verified = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)

        let audioFile = try AVAudioFile(forReading: verified.audioURL)
        let srcFormat = audioFile.processingFormat
        guard srcFormat.channelCount > 0, srcFormat.sampleRate > 0 else {
            throw AuraPlaybackPipelineError.unreadableProcessingFormat
        }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)
        #endif

        let targetFormat: AVAudioFormat
        if verified.sidecar.dsp?.auraRuntimeOutputMode?.lowercased() == "mono" {
            targetFormat = verified.monoFormat ?? AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: srcFormat.sampleRate,
                channels: 1,
                interleaved: false
            )!
        } else {
            targetFormat = srcFormat
        }

        let convKey = "\(srcFormat.sampleRate)_\(srcFormat.channelCount)->\(targetFormat.sampleRate)_\(targetFormat.channelCount)"
        if convKey != converterInputKey {
            sharedConverter = (srcFormat != targetFormat)
                ? AVAudioConverter(from: srcFormat, to: targetFormat)
                : nil
            converterInputKey = convKey
        }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                throw AuraPlaybackPipelineError.engineStartFailed(error.localizedDescription)
            }
        }

        playerNode.stop()
        playerNode.reset()

        audioFile.framePosition = 0
        while audioFile.framePosition < audioFile.length {
            let remaining = AVAudioFrameCount(audioFile.length - audioFile.framePosition)
            let toRead = min(chunkSize, remaining)
            guard toRead > 0 else { break }

            guard let rawBuffer = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: toRead) else {
                break
            }
            try audioFile.read(into: rawBuffer, frameCount: toRead)
            guard rawBuffer.frameLength > 0 else { break }

            let readyBuffer: AVAudioPCMBuffer
            if (verified.sidecar.dsp?.auraRuntimeOutputMode?.lowercased() == "mono") {
                readyBuffer = try validator.enforceMonoIfRequired(
                    buffer: rawBuffer,
                    track: verified,
                    converter: sharedConverter
                )
            } else {
                readyBuffer = rawBuffer
            }

            if readyBuffer.frameLength > 0 {
                playerNode.scheduleBuffer(readyBuffer, completionHandler: nil)
            }
        }

        startPlaybackNode(playerNode)
    }

    func stop() {
        playerNode.stop()
        if engine.isRunning {
            engine.stop()
        }
    }
}
