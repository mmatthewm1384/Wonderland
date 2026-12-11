import XCTest
import CryptoKit
import AVFoundation
@testable import AuraPlayer

final class AuraSidecarAndMonoTests: XCTestCase {
    private var tempDir: URL!
    private var validator: AuraSidecarV15Validator!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("AuraPlayerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        tempDir = base
        validator = AuraSidecarV15Validator()
    }

    override func tearDownWithError() throws {
        if let tempDir, FileManager.default.fileExists(atPath: tempDir.path) {
            try? FileManager.default.removeItem(at: tempDir)
        }
        validator = nil
        tempDir = nil
        try super.tearDownWithError()
    }

    private func writeStereoTestAudio(named name: String, sampleRate: Double = 44_100, frames: AVAudioFrameCount = 1_024) throws -> URL {
        let url = tempDir.appendingPathComponent(name)
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 2,
            interleaved: false
        ) else {
            throw XCTSkip("Could not create stereo Float32 AVAudioFormat")
        }

        let audioFile = try AVAudioFile(forWriting: url, settings: format.settings)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
            throw XCTSkip("Could not allocate stereo PCM buffer")
        }
        buffer.frameLength = frames

        if let left = buffer.floatChannelData?[0], let right = buffer.floatChannelData?[1] {
            for i in 0..<Int(frames) {
                let phase = 2.0 * Double.pi * 440.0 * Double(i) / sampleRate
                left[i] = Float(0.25 * sin(phase))
                right[i] = Float(0.10 * sin(phase))
            }
        }
        try audioFile.write(from: buffer)
        return url
    }

    private func writeSidecarJSON(
        named name: String,
        schemaVersion: String,
        outputFile: String,
        sha256: String,
        channels: Int = 2,
        sampleRateHz: Int = 44_100,
        bitrate: String = "64k",
        targetLufs: Double = -16.0,
        targetDbtp: Double = -1.5,
        auraMonoEnforced: Bool = true
    ) throws -> URL {
        let url = tempDir.appendingPathComponent(name)
        let payload: [String: Any] = [
            "schema_version": schemaVersion,
            "output_file": outputFile,
            "output_path": tempDir.appendingPathComponent(outputFile).path,
            "sha256": sha256,
            "channels": channels,
            "sample_rate_hz": sampleRateHz,
            "bitrate": bitrate,
            "target_lufs": targetLufs,
            "target_dbtp": targetDbtp,
            "aura_mono_enforced": auraMonoEnforced,
            "id": "test_track_01",
            "title": "Test Signal",
            "source_url": "https://example.invalid/watch?v=test_track_01"
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted])
        try data.write(to: url)
        return url
    }

    func testValidV15SidecarAndSHA256Passes() throws {
        let audioURL = try writeStereoTestAudio(named: "valid.wav")
        let digest = try validator.computeSHA256Hex(for: audioURL)
        let sidecarURL = try writeSidecarJSON(
            named: "valid.json",
            schemaVersion: "1.5.0",
            outputFile: audioURL.lastPathComponent,
            sha256: digest.uppercased(),
            auraMonoEnforced: true
        )

        let verified = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
        XCTAssertEqual(verified.sidecar.schemaVersion, "1.5.0")
        XCTAssertEqual(verified.computedSHA256, digest.lowercased())
        XCTAssertEqual(verified.sidecar.dsp?.auraRuntimeOutputMode ?? "mono_enforced", "mono_enforced")
        XCTAssertEqual(verified.monoFormat?.channelCount, 1)
    }

    func testRejectsUnsupportedSchemaVersion() throws {
        let audioURL = try writeStereoTestAudio(named: "v14.wav")
        let digest = try validator.computeSHA256Hex(for: audioURL)
        let sidecarURL = try writeSidecarJSON(
            named: "v14.json",
            schemaVersion: "1.4.0",
            outputFile: audioURL.lastPathComponent,
            sha256: digest
        )

        XCTAssertThrowsError(try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)) { error in
            guard case AuraSidecarValidationError.unsupportedSchemaVersion(let ver) = error else {
                return XCTFail("Expected unsupportedSchemaVersion, got \(error)")
            }
            XCTAssertEqual(ver, "1.4.0")
        }
    }

    func testRejectsSHA256Mismatch() throws {
        let audioURL = try writeStereoTestAudio(named: "tampered.wav")
        let wrongDigest = String(repeating: "a", count: 64)
        let sidecarURL = try writeSidecarJSON(
            named: "tampered.json",
            schemaVersion: "1.5.0",
            outputFile: audioURL.lastPathComponent,
            sha256: wrongDigest
        )

        XCTAssertThrowsError(try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)) { error in
            guard case AuraSidecarValidationError.sha256Mismatch = error else {
                return XCTFail("Expected sha256Mismatch, got \(error)")
            }
        }
    }

    func testEnforceMonoDownmixesStereoBufferToSingleChannel() throws {
        let frames: AVAudioFrameCount = 512
        let audioURL = try writeStereoTestAudio(named: "mono_src.wav", sampleRate: 44_100, frames: frames)
        let digest = try validator.computeSHA256Hex(for: audioURL)
        let sidecarURL = try writeSidecarJSON(
            named: "mono_src.json",
            schemaVersion: "1.5.0",
            outputFile: audioURL.lastPathComponent,
            sha256: digest,
            auraMonoEnforced: true
        )

        let verified = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
        let audioFile = try AVAudioFile(forReading: audioURL)
        guard let stereoBuf = AVAudioPCMBuffer(pcmFormat: audioFile.processingFormat, frameCapacity: frames) else {
            return XCTFail("Failed to allocate stereo PCM buffer")
        }
        try audioFile.read(into: stereoBuf, frameCount: frames)

        let monoBuf = try validator.enforceMonoIfRequired(buffer: stereoBuf, track: verified)
        XCTAssertEqual(monoBuf.format.channelCount, 1)
        XCTAssertGreaterThan(monoBuf.frameLength, 0)
    }

    func testRejectsZeroFrameBufferWhenEnforcingMono() throws {
        let audioURL = try writeStereoTestAudio(named: "zero_frame.wav", frames: 64)
        let digest = try validator.computeSHA256Hex(for: audioURL)
        let sidecarURL = try writeSidecarJSON(
            named: "zero_frame.json",
            schemaVersion: "1.5.0",
            outputFile: audioURL.lastPathComponent,
            sha256: digest,
            auraMonoEnforced: true
        )

        let verified = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
        guard let emptyStereo = AVAudioPCMBuffer(
            pcmFormat: AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100, channels: 2, interleaved: false)!,
            frameCapacity: 64
        ) else {
            return XCTFail("Failed to allocate empty buffer")
        }
        emptyStereo.frameLength = 0

        XCTAssertThrowsError(try validator.enforceMonoIfRequired(buffer: emptyStereo, track: verified)) { error in
            guard case AuraSidecarValidationError.emptyBuffer = error else {
                return XCTFail("Expected emptyBuffer, got \(error)")
            }
        }
    }
}

// === WONDERLAND SIDECAR & VAULT DSP HELPER TESTS START ===
extension AuraSidecarAndMonoTests {
    @MainActor
    func testSidecarLoadAdjacentValidAndMissing() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(
            "SidecarLoad-\(UUID().uuidString)",
            isDirectory: true
        )
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }

        let audioURL = dir.appendingPathComponent("track_01.wav")
        try Data("RIFF".utf8).write(to: audioURL)

        XCTAssertNil(AuraSidecarV15.load(adjacentTo: audioURL))

        let sidecarURL = dir.appendingPathComponent("track_01.json")
        let json = """
        {
          "schemaVersion": "1.5.0",
          "outputFile": "track_01.wav",
          "dsp": { "auraRuntimeOutputMode": "mono_enforced" }
        }
        """.data(using: .utf8)!
        try json.write(to: sidecarURL)

        let loaded = AuraSidecarV15.load(adjacentTo: audioURL)
        XCTAssertEqual(loaded?.schemaVersion, "1.5.0")
        XCTAssertEqual(loaded?.dsp?.auraRuntimeOutputMode, "mono_enforced")
    }

    @MainActor
    func testVaultDSPFormattingAndTransportFlags() {
        let padURL = URL(fileURLWithPath: "/tmp/pad_3.caf")
        XCTAssertEqual(AuraVaultDSPViewModel.trackDisplayTitle(for: padURL), "Pad 3")
        XCTAssertEqual(AuraVaultDSPViewModel.padSlotCode(for: 0), "A1")
        XCTAssertEqual(AuraVaultDSPViewModel.padSlotCode(for: 8), "B1")
        XCTAssertEqual(AuraVaultDSPViewModel.rateText(1.5), "1.50x")
        XCTAssertEqual(AuraVaultDSPViewModel.pitchText(-200), "-200 cents")
        XCTAssertEqual(AuraVaultDSPViewModel.offsetText(150), "150 ms")
        XCTAssertFalse(AuraVaultDSPViewModel.isDSPModified(rate: 1.0, pitchCents: 0, delayMs: 0))
        XCTAssertTrue(AuraVaultDSPViewModel.isDSPModified(rate: 1.1, pitchCents: 0, delayMs: 0))
    }
}
// === WONDERLAND SIDECAR & VAULT DSP HELPER TESTS END ===
