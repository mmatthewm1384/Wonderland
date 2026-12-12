import CryptoKit
import Foundation

public struct AuditLedgerEntry: Codable, Equatable, Sendable {
    public let index: Int
    public let timestampISO8601: String
    public let epistemicTag: String
    public let actor: String
    public let summary: String
    public let previousHash: String
    public let entryHash: String

    public init(
        index: Int,
        timestampISO8601: String,
        epistemicTag: String,
        actor: String,
        summary: String,
        previousHash: String,
        entryHash: String
    ) {
        self.index = index
        self.timestampISO8601 = timestampISO8601
        self.epistemicTag = epistemicTag
        self.actor = actor
        self.summary = summary
        self.previousHash = previousHash
        self.entryHash = entryHash
    }
}

public enum LedgerValidationError: Error, Equatable, Sendable {
    case brokenPreviousLink(index: Int)
    case invalidEntryHash(index: Int)
}

public actor AuditLedgerStore {
    public static let genesisHash = String(repeating: "0", count: 64)
    private let ledgerFileURL: URL
    private var entries: [AuditLedgerEntry] = []

    public init(ledgerFileURL: URL) throws {
        self.ledgerFileURL = ledgerFileURL
        try Self.ensureParentDirectory(for: ledgerFileURL)
        if FileManager.default.fileExists(atPath: ledgerFileURL.path) {
            let raw = try String(contentsOf: ledgerFileURL, encoding: .utf8)
            let decoder = JSONDecoder()
            for line in raw.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).isEmpty {
                let entry = try decoder.decode(AuditLedgerEntry.self, from: Data(line.utf8))
                entries.append(entry)
            }
        }
    }

    public func allEntries() -> [AuditLedgerEntry] {
        entries
    }

    @discardableResult
    public func append(
        epistemicTag: String,
        actor: String,
        summary: String,
        date: Date = Date()
    ) throws -> AuditLedgerEntry {
        let nextIndex = entries.count
        let prevHash = entries.last?.entryHash ?? Self.genesisHash
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let ts = formatter.string(from: date)

        let computedHash = Self.computeHash(
            index: nextIndex,
            timestampISO8601: ts,
            epistemicTag: epistemicTag,
            actor: actor,
            summary: summary,
            previousHash: prevHash
        )

        let entry = AuditLedgerEntry(
            index: nextIndex,
            timestampISO8601: ts,
            epistemicTag: epistemicTag,
            actor: actor,
            summary: summary,
            previousHash: prevHash,
            entryHash: computedHash
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let jsonData = try encoder.encode(entry)
        let line = String(decoding: jsonData, as: UTF8.self) + "\n"

        if let handle = try? FileHandle(forWritingTo: ledgerFileURL) {
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(line.utf8))
        } else {
            try Data(line.utf8).write(to: ledgerFileURL, options: .atomic)
        }

        entries.append(entry)
        return entry
    }

    public func verifyChain() throws -> Bool {
        var expectedPrev = Self.genesisHash
        for (expectedIndex, entry) in entries.enumerated() {
            if entry.index != expectedIndex || entry.previousHash != expectedPrev {
                throw LedgerValidationError.brokenPreviousLink(index: entry.index)
            }
            let recomputed = Self.computeHash(
                index: entry.index,
                timestampISO8601: entry.timestampISO8601,
                epistemicTag: entry.epistemicTag,
                actor: entry.actor,
                summary: entry.summary,
                previousHash: entry.previousHash
            )
            if recomputed != entry.entryHash {
                throw LedgerValidationError.invalidEntryHash(index: entry.index)
            }
            expectedPrev = entry.entryHash
        }
        return true
    }

    public static func computeHash(
        index: Int,
        timestampISO8601: String,
        epistemicTag: String,
        actor: String,
        summary: String,
        previousHash: String
    ) -> String {
        let canonicalPayload = "\(index)|\(timestampISO8601)|\(epistemicTag)|\(actor)|\(summary)|\(previousHash)"
        let digest = SHA256.hash(data: Data(canonicalPayload.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func ensureParentDirectory(for fileURL: URL) throws {
        let parent = fileURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: parent.path) {
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        }
    }
}
