import XCTest
@testable import CrystalCore

final class CrystalCoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try super.tearDownWithError()
    }

    func testSealAndVerifySidecarManifest() throws {
        let targetURL = tempDir.appendingPathComponent("sample.json")
        try Data("{\"ok\":true}".utf8).write(to: targetURL)

        let sealer = SidecarSealer()
        let manifest = try sealer.sealFile(at: targetURL)

        XCTAssertEqual(manifest.schemaVersion, "wonderland.sidecar.v1.5")
        XCTAssertEqual(manifest.targetFileName, "sample.json")
        XCTAssertEqual(manifest.sha256Hex.count, 64)
        XCTAssertTrue(try sealer.verifyFile(at: targetURL, against: manifest))
    }

    func testAuditLedgerChainIntegrity() async throws {
        let ledgerURL = tempDir.appendingPathComponent("ledger.jsonl")
        let store = try AuditLedgerStore(ledgerFileURL: ledgerURL)

        _ = try await store.append(
            epistemicTag: "KNOWN",
            actor: "governance-gate",
            summary: "Initialized WonderlandKit ledger test"
        )
        _ = try await store.append(
            epistemicTag: "PROPOSED",
            actor: "governance-gate",
            summary: "Appended second chained governance event"
        )

        let entries = await store.allEntries()
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries[1].previousHash, entries[0].entryHash)
        let isValid = try await store.verifyChain()
        XCTAssertTrue(isValid)
    }
}
