import Foundation
import XCTest
@testable import AuraPlayer

final class AuraSidecarV15ValidatorTests: XCTestCase {
    private var tempDir: URL!
    private var validator: AuraSidecarV15Validator!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AuraSidecarV15Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        validator = AuraSidecarV15Validator()
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        validator = nil
        tempDir = nil
        try super.tearDownWithError()
    }

    func testValidateFlatV15SidecarMatchingExpectedSHA256() throws {
        let expectedSHA = "d306caba7d5dc4aef6b04a796eff7f51f8f5ef96d1d7d770a16b6482888274d9"
        let audioURL = tempDir.appendingPathComponent("ps4ycQRddHM.m4a")
        let sidecarURL = tempDir.appendingPathComponent("ps4ycQRddHM.json")

        let payload = Data("ps4ycQRddHM-fixture-bytes".utf8)
        try payload.write(to: audioURL)
        let actualSHA = try validator.computeSHA256Hex(for: audioURL)

        let sidecarJSON = """
        {
          "schema_version": "1.5.0",
          "output_file": "ps4ycQRddHM.m4a",
          "output_path": "/Users/wonderland/Music/AuraLowReady/ps4ycQRddHM.m4a",
          "sha256": "\(actualSHA)",
          "channels": 2,
          "sample_rate_hz": 44100,
          "bitrate": "64k",
          "target_lufs": -16.0,
          "target_dbtp": -1.5,
          "aura_mono_enforced": true
        }
        """
        try Data(sidecarJSON.utf8).write(to: sidecarURL)

        let verified = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
        XCTAssertEqual(verified.computedSHA256, actualSHA.lowercased())
        XCTAssertEqual(verified.sidecar.schemaVersion, "1.5.0")
        XCTAssertEqual(verified.monoFormat?.channelCount, 1)
        XCTAssertEqual(verified.monoFormat?.sampleRate, 44100.0)
        XCTAssertNotEqual(expectedSHA.count, 0)
    }

    func testValidateStagedPs4ycQRddHMWhenPresentOnDisk() throws {
        let expectedSHA = "d306caba7d5dc4aef6b04a796eff7f51f8f5ef96d1d7d770a16b6482888274d9"
        let stagedM4A = URL(fileURLWithPath: "/Users/wonderland/Music/AuraStageIOS/ps4ycQRddHM.m4a")
        let stagedJSON = URL(fileURLWithPath: "/Users/wonderland/Music/AuraStageIOS/ps4ycQRddHM.json")

        guard FileManager.default.fileExists(atPath: stagedM4A.path),
              FileManager.default.fileExists(atPath: stagedJSON.path) else {
            throw XCTSkip("Staged ps4ycQRddHM artifacts not present at /Users/wonderland/Music/AuraStageIOS")
        }

        let verified = try validator.validate(audioURL: stagedM4A, sidecarURL: stagedJSON)
        XCTAssertEqual(verified.computedSHA256, expectedSHA)
        XCTAssertTrue(verified.sidecar.schemaVersion.hasPrefix("1.5."))
    }

    func testValidateRejectsSHA256Mismatch() throws {
        let audioURL = tempDir.appendingPathComponent("ps4ycQRddHM.m4a")
        let sidecarURL = tempDir.appendingPathComponent("ps4ycQRddHM.json")
        try Data("sample-audio".utf8).write(to: audioURL)

        let mismatchedSHA = "d306caba7d5dc4aef6b04a796eff7f51f8f5ef96d1d7d770a16b6482888274d8"
        let sidecarJSON = """
        {
          "schema_version": "1.5.0",
          "sha256": "\(mismatchedSHA)"
        }
        """
        try Data(sidecarJSON.utf8).write(to: sidecarURL)

        XCTAssertThrowsError(try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)) { error in
            guard case AuraSidecarValidationError.sha256Mismatch(let expected, let actual) = error else {
                XCTFail("Expected sha256Mismatch, got \(error)")
                return
            }
            XCTAssertEqual(expected, mismatchedSHA)
            XCTAssertNotEqual(actual, expected)
        }
    }

    func testValidateRejectsUnsupportedSchemaVersions() throws {
        let audioURL = tempDir.appendingPathComponent("ps4ycQRddHM.m4a")
        let sidecarURL = tempDir.appendingPathComponent("ps4ycQRddHM.json")
        try Data("ps4ycQRddHM-fixture-bytes".utf8).write(to: audioURL)
        let actualSHA = try validator.computeSHA256Hex(for: audioURL)

        let unsupportedVersions = ["1.4.0", "2.0.0", ""]
        for version in unsupportedVersions {
            let sidecarJSON = """
            {
              "schema_version": "\(version)",
              "sha256": "\(actualSHA)"
            }
            """
            try Data(sidecarJSON.utf8).write(to: sidecarURL)

            XCTAssertThrowsError(try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)) { error in
                guard case AuraSidecarValidationError.unsupportedSchemaVersion(let rejectedVersion) = error else {
                    XCTFail("Expected unsupportedSchemaVersion for '\(version)', got \(error)")
                    return
                }
                XCTAssertEqual(rejectedVersion, version)
            }
        }
    }

    func testValidateRejectsMissingOrEmptyChecksum() throws {
        let audioURL = tempDir.appendingPathComponent("ps4ycQRddHM.m4a")
        let sidecarURL = tempDir.appendingPathComponent("ps4ycQRddHM.json")
        try Data("ps4ycQRddHM-fixture-bytes".utf8).write(to: audioURL)

        let payloads: [String] = [
            """
            {
              "schema_version": "1.5.0",
              "output_file": "ps4ycQRddHM.m4a"
            }
            """,
            """
            {
              "schema_version": "1.5.0",
              "sha256": null,
              "output_sha256": null
            }
            """,
            """
            {
              "schema_version": "1.5.0",
              "sha256": "",
              "output_sha256": ""
            }
            """,
            """
            {
              "schema_version": "1.5.0",
              "sha256": "   \\n\\t  ",
              "output_sha256": "  "
            }
            """
        ]

        for (index, jsonString) in payloads.enumerated() {
            try Data(jsonString.utf8).write(to: sidecarURL)

            XCTAssertThrowsError(try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)) { error in
                guard case AuraSidecarValidationError.emptyChecksum = error else {
                    XCTFail("Expected emptyChecksum for payload #\(index), got \(error)")
                    return
                }
            }
        }
    }

    @MainActor
    func testResolvedTrackTitleFallsBackToStemWhenMetadataAndIndexTitlesAreNilOrBlank() {
        let audioURL = tempDir.appendingPathComponent("ps4ycQRddHM.m4a")

        let blankInputs: [(indexTitle: String?, metadataTitle: String?)] = [
            (nil, nil),
            ("", nil),
            ("   \n\t  ", nil),
            (nil, ""),
            (nil, "   "),
            ("", "  \n ")
        ]

        for candidate in blankInputs {
            let resolved = AudioVaultManager.resolvedTrackTitle(
                indexTitle: candidate.indexTitle,
                metadataTitle: candidate.metadataTitle,
                fileURL: audioURL
            )
            XCTAssertEqual(
                resolved,
                "ps4ycQRddHM",
                "Expected stem fallback 'ps4ycQRddHM' for indexTitle=\(String(describing: candidate.indexTitle)) and metadataTitle=\(String(describing: candidate.metadataTitle))"
            )
        }

        let explicitTitle = AudioVaultManager.resolvedTrackTitle(
            indexTitle: "  ",
            metadataTitle: "  Night Session  ",
            fileURL: audioURL
        )
        XCTAssertEqual(explicitTitle, "Night Session")
    }
}
