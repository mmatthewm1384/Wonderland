import Foundation

public struct WonderlandWorkspacePaths: Sendable {
    public let rootURL: URL
    public let artifactsURL: URL
    public let adrURL: URL
    public let ledgerURL: URL
    public let stagingURL: URL
    public let isAppGroupContainer: Bool

    public init(
        fileManager: FileManager = .default,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        bundle: Bundle = .main
    ) {
        let appGroupID = (bundle.object(forInfoDictionaryKey: "WonderlandAppGroupID") as? String)
            ?? environment["WONDERLAND_APP_GROUP_ID"]
            ?? "group.com.wonderland.shared"

        let configuredRoot = environment["WONDERLAND_ROOT"]
            ?? (bundle.object(forInfoDictionaryKey: "WonderlandWorkspaceRoot") as? String)
            ?? "/Users/wonderland/Wonderland"

        #if os(iOS)
        if let containerURL = fileManager.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            self.rootURL = containerURL
            self.isAppGroupContainer = true
        } else {
            let fallbackBase = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.rootURL = fallbackBase.appendingPathComponent("Wonderland", isDirectory: true)
            self.isAppGroupContainer = false
        }
        #else
        self.rootURL = URL(fileURLWithPath: configuredRoot, isDirectory: true)
        self.isAppGroupContainer = false
        #endif

        self.artifactsURL = rootURL.appendingPathComponent("artifacts", isDirectory: true)
        self.adrURL = artifactsURL.appendingPathComponent("adr", isDirectory: true)
        self.ledgerURL = artifactsURL.appendingPathComponent("ledger", isDirectory: true)
        self.stagingURL = artifactsURL.appendingPathComponent("staging", isDirectory: true)
    }

    public func ensureDirectoriesExist(fileManager: FileManager = .default) throws {
        for url in [rootURL, artifactsURL, adrURL, ledgerURL, stagingURL] {
            if !fileManager.fileExists(atPath: url.path) {
                try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }
}
