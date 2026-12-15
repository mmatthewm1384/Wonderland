import XCTest
@testable import CrystalCore

final class WonderlandWorkspacePathsTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try super.tearDownWithError()
    }

    func testMacOSEnvironmentOverrideAndDerivedSubpaths() {
        let customRoot = tempDir.appendingPathComponent("CustomWonderland", isDirectory: true)
        let paths = WonderlandWorkspacePaths(
            fileManager: .default,
            environment: ["WONDERLAND_ROOT": customRoot.path],
            bundle: .main
        )

        #if os(macOS)
        XCTAssertEqual(paths.rootURL.standardizedFileURL, customRoot.standardizedFileURL)
        XCTAssertFalse(paths.isAppGroupContainer)
        #endif

        XCTAssertEqual(
            paths.artifactsURL.standardizedFileURL,
            customRoot.appendingPathComponent("artifacts", isDirectory: true).standardizedFileURL
        )
        XCTAssertEqual(
            paths.adrURL.standardizedFileURL,
            customRoot.appendingPathComponent("artifacts/adr", isDirectory: true).standardizedFileURL
        )
        XCTAssertEqual(
            paths.ledgerURL.standardizedFileURL,
            customRoot.appendingPathComponent("artifacts/ledger", isDirectory: true).standardizedFileURL
        )
        XCTAssertEqual(
            paths.stagingURL.standardizedFileURL,
            customRoot.appendingPathComponent("artifacts/staging", isDirectory: true).standardizedFileURL
        )
    }

    func testEnsureDirectoriesExistCreatesAndIsIdempotent() throws {
        let customRoot = tempDir.appendingPathComponent("WorkspaceRun", isDirectory: true)
        let paths = WonderlandWorkspacePaths(
            fileManager: .default,
            environment: ["WONDERLAND_ROOT": customRoot.path],
            bundle: .main
        )

        try paths.ensureDirectoriesExist(fileManager: .default)

        for dirURL in [paths.rootURL, paths.artifactsURL, paths.adrURL, paths.ledgerURL, paths.stagingURL] {
            var isDir: ObjCBool = false
            XCTAssertTrue(FileManager.default.fileExists(atPath: dirURL.path, isDirectory: &isDir))
            XCTAssertTrue(isDir.boolValue, "Expected directory at \(dirURL.path)")
        }

        XCTAssertNoThrow(try paths.ensureDirectoriesExist(fileManager: .default))
    }

    func testDefaultMacOSWorkspaceRootWithoutEnvOverride() {
        let emptyEnv: [String: String] = [:]
        let paths = WonderlandWorkspacePaths(
            fileManager: .default,
            environment: emptyEnv,
            bundle: .main
        )

        #if os(macOS)
        XCTAssertEqual(paths.rootURL.path, "/Users/wonderland/Wonderland")
        XCTAssertEqual(paths.ledgerURL.path, "/Users/wonderland/Wonderland/artifacts/ledger")
        XCTAssertEqual(paths.adrURL.path, "/Users/wonderland/Wonderland/artifacts/adr")
        #endif
    }
}
