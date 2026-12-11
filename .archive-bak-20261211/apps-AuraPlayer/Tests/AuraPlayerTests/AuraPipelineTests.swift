import AVFoundation
import XCTest
@testable import AuraPlayer

final class AuraPipelineTests: XCTestCase {
    func testSidecarValidAndMismatch() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let audioURL = tempDir.appendingPathComponent("sample.m4a")
        try Data("sample-audio-bytes".utf8).write(to: audioURL)
        let realHash = try AuraSidecarVerifier.sha256Hex(forFileAt: audioURL)

        let sidecarURL = tempDir.appendingPathComponent("sample.aura.json")
        let validJSON = """
        {
          "schema": "AuraSidecarV15",
          "version": "1.5",
          "created_utc": "2026-12-10T23:47:07Z",
          "track_id": "sample",
          "title": "Sample Track",
          "source": "local://test",
          "tier": "low-ready",
          "target_lufs": -16.0,
          "target_true_peak_dbtp": -1.5,
          "sample_rate_hz": 44100,
          "bitrate": "64k",
          "audio_file": "sample.m4a",
          "sha256": "\(realHash)"
        }
        """
        try Data(validJSON.utf8).write(to: sidecarURL)

        let okStatus = AuraSidecarVerifier.validate(audioURL: audioURL, sidecarURL: sidecarURL)
        XCTAssertEqual(okStatus, .verified(try JSONDecoder().decode(AuraSidecarV15.self, from: Data(validJSON.utf8))))
        XCTAssertEqual(AuraSidecarVerifier.resolvedTitle(forAudioURL: audioURL, status: okStatus), "Sample Track")

        try Data("tampered-bytes".utf8).write(to: audioURL)
        let badStatus = AuraSidecarVerifier.validate(audioURL: audioURL, sidecarURL: sidecarURL)
        switch badStatus {
        case .sidecarHashMismatch(let expected, let actual, _):
            XCTAssertEqual(expected, realHash)
            XCTAssertNotEqual(expected, actual)
        default:
            XCTFail("Expected sidecarHashMismatch, got \(badStatus)")
        }
    }

    func testCrossfeedEmptyBufferGuard() {
        let dsp = BinauralCrossfeedDSP()
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
        let emptyBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64)!
        emptyBuffer.frameLength = 0
        dsp.processInPlace(buffer: emptyBuffer)
        XCTAssertEqual(emptyBuffer.frameLength, 0)
    }
}
