import AVFoundation
import Foundation

public struct BinauralCrossfeedDSP: Sendable {
    public var crossfeedMix: Float = 0.28
    public var delaySamples: Int = 18

    public init(crossfeedMix: Float = 0.28, delaySamples: Int = 18) {
        self.crossfeedMix = min(max(crossfeedMix, 0.0), 1.0)
        self.delaySamples = max(1, min(delaySamples, 256))
    }

    public func processInPlace(buffer: AVAudioPCMBuffer) {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return }
        guard let floatData = buffer.floatChannelData else { return }
        guard Int(buffer.format.channelCount) >= 2 else { return }

        let left = floatData[0]
        let right = floatData[1]
        let mix = crossfeedMix
        let dry = 1.0 - mix * 0.5
        let delay = min(delaySamples, max(0, frameCount - 1))

        for i in 0..<frameCount {
            let lIn = left[i]
            let rIn = right[i]
            let lDelayed = i >= delay ? left[i - delay] : lIn
            let rDelayed = i >= delay ? right[i - delay] : rIn

            left[i] = lIn * dry + rDelayed * mix
            right[i] = rIn * dry + lDelayed * mix
        }
    }
}
