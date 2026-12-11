import CryptoKit
import Foundation

public struct AuraSidecarV15: Codable, Sendable, Equatable {
    public let schema: String
    public let version: String
    public let createdUtc: String
    public let trackId: String
    public let title: String
    public let source: String
    public let tier: String
    public let targetLufs: Double
    public let targetTruePeakDbtp: Double
    public let sampleRateHz: Int
    public let bitrate: String
    public let audioFile: String
    public let sha256: String

    enum CodingKeys: String, CodingKey {
        case schema, version
        case createdUtc = "created_utc"
        case trackId = "track_id"
        case title, source, tier
        case targetLufs = "target_lufs"
        case targetTruePeakDbtp = "target_true_peak_dbtp"
        case sampleRateHz = "sample_rate_hz"
        case bitrate
        case audioFile = "audio_file"
        case sha256
    }
}

public enum SidecarValidationStatus: Sendable, Equatable {
    case verified(AuraSidecarV15)
    case missingSidecar
    case sidecarHashMismatch(expected: String, actual: String, fallbackSidecar: AuraSidecarV15?)
    case malformedSidecar(reason: String)
}

public enum AuraSidecarVerifier {
    public static func sha256Hex(forFileAt url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 64 * 1024) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func sidecarURL(forAudioURL audioURL: URL) -> URL {
        audioURL.deletingPathExtension().appendingPathExtension("aura.json")
    }

    public static func validate(audioURL: URL, sidecarURL: URL? = nil) -> SidecarValidationStatus {
        let targetSidecar = sidecarURL ?? Self.sidecarURL(forAudioURL: audioURL)
        guard FileManager.default.fileExists(atPath: targetSidecar.path) else {
            return .missingSidecar
        }
        let decoded: AuraSidecarV15
        do {
            let raw = try Data(contentsOf: targetSidecar)
            decoded = try JSONDecoder().decode(AuraSidecarV15.self, from: raw)
        } catch {
            return .malformedSidecar(reason: error.localizedDescription)
        }
        let actualHash: String
        do {
            actualHash = try sha256Hex(forFileAt: audioURL).lowercased()
        } catch {
            return .malformedSidecar(reason: error.localizedDescription)
        }
        let expectedHash = decoded.sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard actualHash == expectedHash else {
            return .sidecarHashMismatch(expected: expectedHash, actual: actualHash, fallbackSidecar: decoded)
        }
        return .verified(decoded)
    }

    public static func resolvedTitle(forAudioURL audioURL: URL, status: SidecarValidationStatus) -> String {
        switch status {
        case .verified(let s):
            let t = s.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? fallbackTitle(from: audioURL) : t
        case .sidecarHashMismatch(_, _, let s):
            if let t = s?.title.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { return t }
            return fallbackTitle(from: audioURL)
        case .missingSidecar, .malformedSidecar:
            return fallbackTitle(from: audioURL)
        }
    }

    public static func fallbackTitle(from audioURL: URL) -> String {
        let stem = audioURL.deletingPathExtension().lastPathComponent
        let cleaned = stem.replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Untitled Track" : cleaned
    }
}
