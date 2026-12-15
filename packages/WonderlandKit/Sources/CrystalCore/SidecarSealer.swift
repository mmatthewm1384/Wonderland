import CryptoKit
import Foundation

public struct SidecarManifest: Codable, Equatable, Sendable {
    public let schemaVersion: String
    public let targetFileName: String
    public let sha256Hex: String
    public let byteCount: Int
    public let sealedAtISO8601: String

    public init(
        schemaVersion: String = "wonderland.sidecar.v1.5",
        targetFileName: String,
        sha256Hex: String,
        byteCount: Int,
        sealedAtISO8601: String
    ) {
        self.schemaVersion = schemaVersion
        self.targetFileName = targetFileName
        self.sha256Hex = sha256Hex
        self.byteCount = byteCount
        self.sealedAtISO8601 = sealedAtISO8601
    }
}

public enum SidecarSealerError: Error, Equatable, Sendable {
    case digestMismatch(expected: String, actual: String)
    case unreadableFile(URL)
}

public struct SidecarSealer: Sendable {
    public init() {}

    public static func sha256Hex(for data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public func sealFile(at fileURL: URL, now: Date = Date()) throws -> SidecarManifest {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw SidecarSealerError.unreadableFile(fileURL)
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        return SidecarManifest(
            schemaVersion: "wonderland.sidecar.v1.5",
            targetFileName: fileURL.lastPathComponent,
            sha256Hex: Self.sha256Hex(for: data),
            byteCount: data.count,
            sealedAtISO8601: formatter.string(from: now)
        )
    }

    public func verifyFile(at fileURL: URL, against manifest: SidecarManifest) throws -> Bool {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw SidecarSealerError.unreadableFile(fileURL)
        }

        let actual = Self.sha256Hex(for: data)
        let expected = manifest.sha256Hex.lowercased()
        guard actual == expected else {
            throw SidecarSealerError.digestMismatch(expected: expected, actual: actual)
        }
        return true
    }
}
