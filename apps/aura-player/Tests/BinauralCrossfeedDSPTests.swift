import XCTest
@testable import AuraPlayer

final class BinauralCrossfeedDSPTests: XCTestCase {
    func testCrossfeedBleedsLeftIntoRightWithDelay() {
        let dsp = BinauralCrossfeedDSP(sampleRate: 48000.0, cutoffHz: 700.0, delayMs: 0.30, crossfeedDb: -10.5, dryDb: -1.0)
        let frameCount = 256
        var left = [Float](repeating: 0.0, count: frameCount)
        var right = [Float](repeating: 0.0, count: frameCount)

        for i in 0..<frameCount {
            left[i] = sin(2.0 * Float.pi * 440.0 * Float(i) / 48000.0) * 0.5
        }

        left.withUnsafeMutableBufferPointer { lPtr in
            right.withUnsafeMutableBufferPointer { rPtr in
                dsp.processInPlace(left: lPtr.baseAddress!, right: rPtr.baseAddress!, frameCount: frameCount)
            }
        }

        XCTAssertEqual(right[0], 0.0, accuracy: 1e-6)
        let tailMax = right[40..<frameCount].map(abs).max() ?? 0.0
        XCTAssertGreaterThan(tailMax, 0.01)
        XCTAssertLessThan(tailMax, 0.25)
    }
}
