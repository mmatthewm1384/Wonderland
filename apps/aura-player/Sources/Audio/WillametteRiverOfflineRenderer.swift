import AVFAudio
import AVFoundation
import AudioToolbox
import Accelerate
import Foundation

final class WillametteRiverOfflineRenderer {
    struct RenderConfig {
        var highPassHz: Float = 65.0
        var grindLowMidHz: Float = 240.0
        var grindLowMidGainDB: Float = -3.5
        var grindPresenceHz: Float = 2850.0
        var grindPresenceGainDB: Float = -3.0
        var airShelfHz: Float = 7500.0
        var airShelfGainDB: Float = -1.5
        var compressorThresholdDB: Float = -18.0
        var compressorHeadroomDB: Float = 4.5
        var targetLUFS: Float = -16.0
        var targetPeakDBTP: Float = -1.5
    }

    struct PassOneMetrics {
        let integratedLUFS: Float
        let peakDBFS: Float
    }

    func renderTwoPass(
        inputURL: URL,
        outputURL: URL,
        config: RenderConfig = RenderConfig()
    ) throws -> PassOneMetrics {
        // Pass 1: Render DSP-smoothed float buffer and measure loudness + peak
        let (smoothedBuffer, sampleRate) = try renderSmoothedBuffer(inputURL: inputURL, config: config)
        let metrics = try measureMetrics(buffer: smoothedBuffer, sampleRate: sampleRate)

        // Pass 2: Compute gain to hit -16 LUFS, capped so peak never exceeds -1.5 dBTP
        let lufsGainDB = config.targetLUFS - metrics.integratedLUFS
        let maxSafeGainDB = config.targetPeakDBTP - metrics.peakDBFS
        let appliedGainDB = min(lufsGainDB, maxSafeGainDB)

        applyGain(buffer: smoothedBuffer, gainDB: appliedGainDB)

        let outFile = try AVAudioFile(
            forWriting: outputURL,
            settings: smoothedBuffer.format.settings
        )
        try outFile.write(from: smoothedBuffer)

        return metrics
    }

    private func renderSmoothedBuffer(
        inputURL: URL,
        config: RenderConfig
    ) throws -> (AVAudioPCMBuffer, Double) {
        let sourceFile = try AVAudioFile(forReading: inputURL)
        let format = sourceFile.processingFormat
        let totalFrames = AVAudioFrameCount(sourceFile.length)
        guard totalFrames > 0 else {
            throw NSError(domain: "WillametteRenderer", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Input audio file has 0 frames."
            ])
        }

        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let eq = AVAudioUnitEQ(numberOfBands: 4)
        #if os(iOS) || targetEnvironment(macCatalyst)
        let dynamics = AVAudioUnitDynamicsProcessor()
        #endif

        eq.bands[0].filterType = .highPass
        eq.bands[0].frequency = config.highPassHz
        eq.bands[0].bandwidth = 0.9
        eq.bands[0].bypass = false

        eq.bands[1].filterType = .parametric
        eq.bands[1].frequency = config.grindLowMidHz
        eq.bands[1].bandwidth = 1.0
        eq.bands[1].gain = config.grindLowMidGainDB
        eq.bands[1].bypass = false

        eq.bands[2].filterType = .parametric
        eq.bands[2].frequency = config.grindPresenceHz
        eq.bands[2].bandwidth = 0.85
        eq.bands[2].gain = config.grindPresenceGainDB
        eq.bands[2].bypass = false

        eq.bands[3].filterType = .highShelf
        eq.bands[3].frequency = config.airShelfHz
        eq.bands[3].bandwidth = 1.0
        eq.bands[3].gain = config.airShelfGainDB
        eq.bands[3].bypass = false

        #if os(iOS) || targetEnvironment(macCatalyst)
        dynamics.threshold = config.compressorThresholdDB
        dynamics.headRoom = config.compressorHeadroomDB
        dynamics.expansionRatio = 1.0
        dynamics.expansionThreshold = -120.0
        dynamics.attackTime = 0.025
        dynamics.releaseTime = 0.160
        dynamics.overallGain = 0.0
        dynamics.bypass = false
        #endif

        engine.attach(player)
        engine.attach(eq)
        #if os(iOS) || targetEnvironment(macCatalyst)
        engine.attach(dynamics)
        #endif

        engine.connect(player, to: eq, format: format)
        #if os(iOS) || targetEnvironment(macCatalyst)
        engine.connect(eq, to: dynamics, format: format)
        engine.connect(dynamics, to: engine.mainMixerNode, format: format)
        #else
        engine.connect(eq, to: engine.mainMixerNode, format: format)
        #endif

        let maxChunkFrames: AVAudioFrameCount = 4096
        try engine.enableManualRenderingMode(
            .offline,
            format: format,
            maximumFrameCount: maxChunkFrames
        )

        try engine.start()
        player.scheduleFile(sourceFile, at: nil)
        player.play()

        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: engine.manualRenderingFormat,
            frameCapacity: totalFrames
        ),
        let chunkBuffer = AVAudioPCMBuffer(
            pcmFormat: engine.manualRenderingFormat,
            frameCapacity: maxChunkFrames
        ) else {
            throw NSError(domain: "WillametteRenderer", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Failed to allocate offline render buffers."
            ])
        }

        while engine.manualRenderingSampleTime < sourceFile.length {
            let remaining = AVAudioFrameCount(sourceFile.length - engine.manualRenderingSampleTime)
            let framesToRender = min(remaining, maxChunkFrames)
            let status = try engine.renderOffline(framesToRender, to: chunkBuffer)

            switch status {
            case .success:
                append(chunkBuffer, to: outputBuffer)
            case .insufficientDataFromInputNode:
                break
            case .cannotDoInCurrentContext:
                continue
            case .error:
                throw NSError(domain: "WillametteRenderer", code: 3, userInfo: [
                    NSLocalizedDescriptionKey: "AVAudioEngine offline render error."
                ])
            @unknown default:
                break
            }
        }

        player.stop()
        engine.stop()
        return (outputBuffer, format.sampleRate)
    }

    private func measureMetrics(buffer: AVAudioPCMBuffer, sampleRate: Double) throws -> PassOneMetrics {
        guard let channelData = buffer.floatChannelData else {
            throw NSError(domain: "WillametteRenderer", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "Missing float channel data for metering."
            ])
        }

        let channels = Int(buffer.format.channelCount)
        let frameCount = Int(buffer.frameLength)
        guard channels > 0, frameCount > 0 else {
            return PassOneMetrics(integratedLUFS: -70.0, peakDBFS: -120.0)
        }

        // Peak measurement via Accelerate vDSP_maxmgv
        var maxPeak: Float = 0.0
        for ch in 0..<channels {
            var chPeak: Float = 0.0
            vDSP_maxmgv(channelData[ch], 1, &chPeak, vDSP_Length(frameCount))
            maxPeak = max(maxPeak, chPeak)
        }
        let peakDBFS = maxPeak > 1e-9 ? (20.0 * log10f(maxPeak)) : -120.0

        // 400 ms block mean-square loudness with -70 LUFS absolute gate
        let blockFrames = max(1, Int(round(sampleRate * 0.4)))
        let stepFrames = max(1, Int(round(sampleRate * 0.1))) // 75% overlap (100 ms hop)
        var gatedPowers: [Double] = []

        var start = 0
        while start + blockFrames <= frameCount {
            var blockMeanSquareSum: Double = 0.0
            for ch in 0..<channels {
                var meanSquare: Float = 0.0
                vDSP_measqv(channelData[ch].advanced(by: start), 1, &meanSquare, vDSP_Length(blockFrames))
                blockMeanSquareSum += Double(meanSquare)
            }
            let avgPower = blockMeanSquareSum / Double(channels)
            let blockLUFS = avgPower > 1e-12 ? (-0.691 + 10.0 * log10(avgPower)) : -70.0
            if blockLUFS > -70.0 {
                gatedPowers.append(avgPower)
            }
            start += stepFrames
        }

        let integratedLUFS: Float
        if gatedPowers.isEmpty {
            integratedLUFS = -70.0
        } else {
            let meanGatedPower = gatedPowers.reduce(0.0, +) / Double(gatedPowers.count)
            integratedLUFS = Float(-0.691 + 10.0 * log10(max(meanGatedPower, 1e-12)))
        }

        return PassOneMetrics(integratedLUFS: integratedLUFS, peakDBFS: peakDBFS)
    }

    private func applyGain(buffer: AVAudioPCMBuffer, gainDB: Float) {
        guard let channelData = buffer.floatChannelData else { return }
        let channels = Int(buffer.format.channelCount)
        let frameCount = vDSP_Length(buffer.frameLength)
        guard frameCount > 0 else { return }

        var linearGain = powf(10.0, gainDB / 20.0)
        for ch in 0..<channels {
            vDSP_vsmul(channelData[ch], 1, &linearGain, channelData[ch], 1, frameCount)
        }
    }

    private func append(_ src: AVAudioPCMBuffer, to dst: AVAudioPCMBuffer) {
        guard let srcData = src.floatChannelData,
              let dstData = dst.floatChannelData else { return }
        let channels = Int(dst.format.channelCount)
        let count = Int(src.frameLength)
        let offset = Int(dst.frameLength)
        guard offset + count <= Int(dst.frameCapacity) else { return }

        for ch in 0..<channels {
            dstData[ch].advanced(by: offset).update(from: srcData[ch], count: count)
        }
        dst.frameLength += src.frameLength
    }
}
