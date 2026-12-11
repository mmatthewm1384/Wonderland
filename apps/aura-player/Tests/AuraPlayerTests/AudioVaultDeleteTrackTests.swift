import XCTest
@testable import AuraPlayer

final class AudioVaultDeleteTrackTests: XCTestCase {
    private var tempDir: URL!
    private var fileManager: FileManager!

    override func setUpWithError() throws {
        try super.setUpWithError()
        fileManager = FileManager.default
        tempDir = fileManager.temporaryDirectory
            .appendingPathComponent("AuraVaultDeleteTests-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir, fileManager.fileExists(atPath: tempDir.path) {
            try? fileManager.removeItem(at: tempDir)
        }
        try super.tearDownWithError()
    }

    func testDeleteVaultTrackStopsActivePlaybackAndRemovesFileAndSidecars() async throws {
        let trackURL = tempDir.appendingPathComponent("pad_2.caf")
        let auraSidecarURL = tempDir.appendingPathComponent("pad_2.aura.json")
        let jsonSidecarURL = tempDir.appendingPathComponent("pad_2.json")
        let keepURL = tempDir.appendingPathComponent("pad_3.caf")

        try Data("caf-audio-bytes".utf8).write(to: trackURL)
        try Data("{\"schema\":\"AuraSidecarV15\"}".utf8).write(to: auraSidecarURL)
        try Data("{\"id\":\"pad_2\"}".utf8).write(to: jsonSidecarURL)
        try Data("keep-audio-bytes".utf8).write(to: keepURL)

        let fm = fileManager!
        let vault = tempDir!
        let (stopCallCount, remaining) = try await MainActor.run {
            var count = 0
            let manager = AudioVaultManager()
            let rem = try manager.deleteVaultTrack(
                at: trackURL,
                activePlayingURL: trackURL,
                stopPlayback: { count += 1 }
            )
            return (count, rem)
        }

        XCTAssertEqual(stopCallCount, 1, "Expected active playback stop callback to run once")
        XCTAssertFalse(fileManager.fileExists(atPath: trackURL.path))
        XCTAssertFalse(fileManager.fileExists(atPath: auraSidecarURL.path))
        XCTAssertFalse(fileManager.fileExists(atPath: jsonSidecarURL.path))
        XCTAssertTrue(fileManager.fileExists(atPath: keepURL.path))
        XCTAssertEqual(remaining.map(\URL.lastPathComponent), ["pad_3.caf"])
    }
}
