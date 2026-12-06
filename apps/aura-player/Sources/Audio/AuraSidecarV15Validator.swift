// >>> AURA_SIDECAR_V15_VALIDATOR_START
import Foundation
import CryptoKit
import AVFoundation

struct AuraSidecarV15: Decodable {
    let schemaVersion: String
    let outputFile: String
    let outputPath: String?
    let sha256: String
    let channels: Int
    let sampleRateHz: Int
    let bitrate: String
    let targetLufs: Double
    let targetDbtp: Double
    let auraMonoEnforced: Bool
    let id: String?
    let title: String?
    let sourceUrl: String?

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case outputFile = "output_file"
        case outputPath = "output_path"
        case sha256
        case channels
        case sampleRateHz = "sample_rate_hz"
        case bitrate
        case targetLufs = "target_lufs"
        case targetDbtp = "target_dbtp"
        case auraMonoEnforced = "aura_mono_enforced"
        case id
        case title
        case sourceUrl = "source_url"
    }
}

enum AuraSidecarValidationError: Error, LocalizedError {
    case missingAudioFile(URL)
    case missingSidecarFile(URL)
    case unsupportedSchemaVersion(String)
    case emptyChecksum
    case sha256Mismatch(expected: String, actual: String)
    case invalidAudioFormat(String)
    case emptyBuffer

    var errorDescription: String? {
        switch self {
        case .missingAudioFile(let url):
            return "Missing audio file at \(url.path)"
        case .missingSidecarFile(let url):
            return "Missing sidecar JSON at \(url.path)"
        case .unsupportedSchemaVersion(let ver):
            return "Unsupported sidecar schema_version '\(ver)' (expected '1.5.0')"
        case .emptyChecksum:
            return "Sidecar sha256 digest is empty"
        case .sha256Mismatch(let expected, let actual):
            return "SHA-256 mismatch: expected \(expected), got \(actual)"
        case .invalidAudioFormat(let detail):
            return "Invalid AVAudioFormat: \(detail)"
        case .emptyBuffer:
            return "Audio buffer has zero frames"
        }
    }
}

struct VerifiedAuraTrack {
    let sidecar: AuraSidecarV15
    let audioURL: URL
    let sidecarURL: URL
    let computedSHA256: String
    let monoFormat: AVAudioFormat?
}

final class AuraSidecarV15Validator {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func computeSHA256Hex(for fileURL: URL, chunkSize: Int = 65_536) throws -> String {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw AuraSidecarValidationError.missingAudioFile(fileURL)
        }
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: chunkSize) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    func validate(audioURL: URL, sidecarURL: URL) throws -> VerifiedAuraTrack {
        guard fileManager.fileExists(atPath: audioURL.path) else {
            throw AuraSidecarValidationError.missingAudioFile(audioURL)
        }
        guard fileManager.fileExists(atPath: sidecarURL.path) else {
            throw AuraSidecarValidationError.missingSidecarFile(sidecarURL)
        }

        let sidecarData = try Data(contentsOf: sidecarURL)
        let sidecar = try JSONDecoder().decode(AuraSidecarV15.self, from: sidecarData)

        guard sidecar.schemaVersion == "1.5.0" else {
            throw AuraSidecarValidationError.unsupportedSchemaVersion(sidecar.schemaVersion)
        }

        let expectedHash = sidecar.sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !expectedHash.isEmpty else {
            throw AuraSidecarValidationError.emptyChecksum
        }

        let actualHash = try computeSHA256Hex(for: audioURL).lowercased()
        guard actualHash == expectedHash else {
            throw AuraSidecarValidationError.sha256Mismatch(expected: expectedHash, actual: actualHash)
        }

        let monoFormat: AVAudioFormat?
        if sidecar.auraMonoEnforced {
            guard let fmt = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: Double(sidecar.sampleRateHz),
                channels: 1,
                interleaved: false
            ) else {
                throw AuraSidecarValidationError.invalidAudioFormat(
                    "Unable to construct 1-channel Float32 format at \(sidecar.sampleRateHz) Hz"
                )
            }
            monoFormat = fmt
        } else {
            monoFormat = nil
        }

        return VerifiedAuraTrack(
            sidecar: sidecar,
            audioURL: audioURL,
            sidecarURL: sidecarURL,
            computedSHA256: actualHash,
            monoFormat: monoFormat
        )
    }

    func enforceMonoIfRequired(
        buffer: AVAudioPCMBuffer,
        track: VerifiedAuraTrack,
        converter: AVAudioConverter? = nil
    ) throws -> AVAudioPCMBuffer {
        guard buffer.frameLength > 0 else {
            throw AuraSidecarValidationError.emptyBuffer
        }
        guard track.sidecar.auraMonoEnforced, let targetFormat = track.monoFormat else {
            return buffer
        }
        if buffer.format.channelCount == 1 && buffer.format.sampleRate == targetFormat.sampleRate {
            return buffer
        }

        let activeConverter: AVAudioConverter
        if let provided = converter {
            activeConverter = provided
        } else {
            guard let created = AVAudioConverter(from: buffer.format, to: targetFormat) else {
                throw AuraSidecarValidationError.invalidAudioFormat(
                    "Cannot convert from \(buffer.format) to mono \(targetFormat)"
                )
            }
            activeConverter = created
        }

        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = max(AVAudioFrameCount(1), AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)))
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
            throw AuraSidecarValidationError.invalidAudioFormat("Failed to allocate mono output PCM buffer")
        }

        var conversionError: NSError?
        var suppliedInput = false
        let status = activeConverter.convert(to: outBuffer, error: &conversionError) { _, outStatus in
            if suppliedInput {
                outStatus.pointee = .noDataNow
                return nil
            }
            suppliedInput = true
            outStatus.pointee = .haveData
            return buffer
        }

        if let conversionError {
            throw conversionError
        }
        guard status != .error, outBuffer.frameLength > 0 else {
            throw AuraSidecarValidationError.emptyBuffer
        }
        return outBuffer
    }
}
// <<< AURA_SIDECAR_V15_VALIDATOR_END
