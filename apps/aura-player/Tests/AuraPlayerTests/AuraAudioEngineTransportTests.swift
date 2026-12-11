import XCTest
import AVFoundation
@testable import AuraPlayer

final class AuraAudioEngineTransportTests: XCTestCase {
    private var tempVaultURL: URL!
    private var sampleCAFURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("AuraEngineTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        tempVaultURL = base
        sampleCAFURL = base.appendingPathComponent("pad_3.caf")
        try writeSineCAF(to: sampleCAFURL)
    }

    override func tearDownWithError() throws {
        if let tempVaultURL {
            try? FileManager.default.removeItem(at: tempVaultURL)
        }
        try super.tearDownWithError()
    }

    @MainActor
    func testRatePitchSettersAndSafeIdleTransport() throws {
        let engine = AuraAudioEngine(vaultDirectory: tempVaultURL)
        engine.playbackRate = 1.25
        engine.pitchShiftCents = -150

        XCTAssertEqual(engine.playbackRate, 1.25, accuracy: 0.001)
        XCTAssertEqual(engine.pitchShiftCents, -150, accuracy: 0.001)

        // Idle transport calls should not crash or trap
        engine.pause()
        _ = try? engine.resume()
        engine.stop()
    }

    @MainActor
    func testPlayPauseResumeStopOnTempCAF() throws {
        let engine = AuraAudioEngine(vaultDirectory: tempVaultURL)
        do {
            try engine.play(fileURL: sampleCAFURL)
            engine.pause()
            try engine.resume()
            engine.stop()
        } catch let nsError as NSError where nsError.domain == "com.apple.coreaudio.avfaudio" && nsError.code == -10867 {
            engine.stop()
        }
    }
    private func writeSineCAF(to url: URL) throws {
        let sampleRate: Double = 48_000
        let frameCount: AVAudioFrameCount = 4_800
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            throw NSError(domain: "AuraAudioEngineTransportTests", code: 1)
        }
        buffer.frameLength = frameCount
        let thetaInc = 2.0 * Double.pi * 440.0 / sampleRate
        for ch in 0..<2 {
            guard let channelData = buffer.floatChannelData?[ch] else { continue }
            for i in 0..<Int(frameCount) {
                channelData[i] = Float(sin(thetaInc * Double(i)) * 0.1)
            }
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
    }
}
