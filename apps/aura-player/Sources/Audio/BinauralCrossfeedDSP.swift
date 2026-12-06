import AVFoundation
import Foundation

final class BinauralCrossfeedDSP: @unchecked Sendable {
    private var sampleRate: Double
    private var alpha: Double
    private var delaySamples: Double
    private var gXf: Float
    private var gDry: Float

    private var bufLen: Int
    private var bufL: UnsafeMutablePointer<Float>
    private var bufR: UnsafeMutablePointer<Float>
    private var writeIdx: Int = 0

    private var lpL: Float = 0.0
    private var lpR: Float = 0.0

    var isEnabled: Bool = true

    init(
        sampleRate: Double = 48000.0,
        cutoffHz: Double = 700.0,
        delayMs: Double = 0.30,
        crossfeedDb: Double = -10.5,
        dryDb: Double = -1.0
    ) {
        self.sampleRate = sampleRate
        self.alpha = 1.0 - exp(-2.0 * Double.pi * cutoffHz / sampleRate)
        self.delaySamples = max(0.0, (delayMs * 1e-3) * sampleRate)
        self.gXf = Float(pow(10.0, crossfeedDb / 20.0))
        self.gDry = Float(pow(10.0, dryDb / 20.0))

        self.bufLen = max(32, Int(ceil(self.delaySamples)) + 8)
        self.bufL = UnsafeMutablePointer<Float>.allocate(capacity: bufLen)
        self.bufR = UnsafeMutablePointer<Float>.allocate(capacity: bufLen)
        self.bufL.initialize(repeating: 0.0, count: bufLen)
        self.bufR.initialize(repeating: 0.0, count: bufLen)
    }

    deinit {
        bufL.deallocate()
        bufR.deallocate()
    }

    func reset() {
        bufL.update(repeating: 0.0, count: bufLen)
        bufR.update(repeating: 0.0, count: bufLen)
        writeIdx = 0
        lpL = 0.0
        lpR = 0.0
    }

    @inline(__always)
    private func readFractional(_ buf: UnsafeMutablePointer<Float>) -> Float {
        var readPos = Double(writeIdx) - delaySamples
        while readPos < 0 { readPos += Double(bufLen) }
        let idx0 = Int(readPos) % bufLen
        let idx1 = (idx0 + 1) % bufLen
        let frac = Float(readPos - floor(readPos))
        return (1.0 - frac) * buf[idx0] + frac * buf[idx1]
    }

    func processInPlace(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frameCount: Int) {
        guard isEnabled else { return }
        let a = Float(alpha)

        for i in 0..<frameCount {
            let inL = left[i]
            let inR = right[i]

            bufL[writeIdx] = inL
            bufR[writeIdx] = inR

            let delL = readFractional(bufL)
            let delR = readFractional(bufR)

            lpL += a * (delL - lpL)
            lpR += a * (delR - lpR)

            let outL = gDry * inL + gXf * lpR
            let outR = gDry * inR + gXf * lpL
            if monoOutputEnforced {
                let mono = 0.5 * (outL + outR)
                left[i] = mono
                right[i] = mono
            } else {
                left[i] = outL
                right[i] = outR
            }

            writeIdx = (writeIdx + 1) % bufLen
        }
    }

    // >>> wonderland-enforced-mono-output >>>
public var monoOutputEnforced: Bool = true

@inline(__always)
public func enforceMonoSample(left: Float, right: Float, channelCount: Int) -> Float {
    guard monoOutputEnforced else { return left }
    if channelCount <= 1 { return left }
    return 0.5 * (left + right)
}

public func enforceMonoBuffer(_ buffer: AVAudioPCMBuffer) {
    guard monoOutputEnforced,
          let chData = buffer.floatChannelData,
          buffer.frameLength > 0 else { return }
    let frames = Int(buffer.frameLength)
    let chCount = Int(buffer.format.channelCount)
    guard chCount >= 2 else { return }
    let lPtr = chData[0]
    let rPtr = chData[1]
    for i in 0..<frames {
        let mono = 0.5 * (lPtr[i] + rPtr[i])
        lPtr[i] = mono
        rPtr[i] = mono
    }
}
// <<< wonderland-enforced-mono-output <<<
}
