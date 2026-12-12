import Foundation
import AVFAudio

enum AuraBufferGuard {
    static func hasAudibleFrames(_ buffer: AVAudioPCMBuffer, minPeak: Float = 0.0001) -> Bool {
        let frames = Int(buffer.frameLength)
        guard frames > 0, let floatData = buffer.floatChannelData else { return false }
        let channels = Int(buffer.format.channelCount)
        guard channels > 0 else { return false }

        var peak: Float = 0
        for ch in 0..<channels {
            let samples = floatData[ch]
            for i in 0..<frames {
                let mag = abs(samples[i])
                if mag > peak {
                    peak = mag
                    if peak >= minPeak {
                        return true
                    }
                }
            }
        }
        return false
    }
}
