import Foundation

public struct AuraSidecarV15: Codable, Sendable {
    public struct StreamInfo: Codable, Sendable {
        public let codec: String?
        public let channels: Int?
        public let channelLayout: String?
        public let sampleRateHz: Double?
        public let bitrate: String?
        public let durationSec: Double?
        public let peakDbfs: Double?
    }

    public struct DSPInfo: Codable, Sendable {
        public let chain: String?
        public let fadeInMs: Int?
        public let fadeOutMs: Int?
        public let loudnormMode: String?
        public let fileChannels: Int?
        public let fileChannelLayout: String?
        public let auraRuntimeOutputMode: String?
        public let hasCoverArt: Bool?
    }

    public struct MeasuredInfo: Codable, Sendable {
        public let inputILufs: Double?
        public let inputTpDbtp: Double?
        public let inputLraLu: Double?
        public let inputThreshLufs: Double?
    }

    public struct GainInfo: Codable, Sendable {
        public let targetOffsetDb: Double?
        public let computedGainDb: Double?
    }

    public struct MetadataInfo: Codable, Sendable {
        public let title: String?
        public let artist: String?
        public let album: String?
        public let date: String?
    }

    public let schemaVersion: String
    public let createdAt: String?
    public let tier: String?
    public let sourceUrl: String?
    public let sourceFile: String?
    public let sourceSha256: String?
    public let outputFile: String?
    public let sha256: String?
    public let outputSha256: String?
    public let stream: StreamInfo?
    public let dsp: DSPInfo?
    public let targetLufs: Double?
    public let targetTruePeakDbtp: Double?
    public let measured: MeasuredInfo?
    public let gain: GainInfo?
    public let metadata: MetadataInfo?

    public static func load(adjacentTo audioURL: URL) -> AuraSidecarV15? {
        let sidecarURL = audioURL.deletingPathExtension().appendingPathExtension("json")
        let scoped = sidecarURL.startAccessingSecurityScopedResource()
        defer {
            if scoped { sidecarURL.stopAccessingSecurityScopedResource() }
        }
        guard FileManager.default.fileExists(atPath: sidecarURL.path),
              let data = try? Data(contentsOf: sidecarURL, options: .mappedIfSafe) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let parsed = try? decoder.decode(AuraSidecarV15.self, from: data),
              parsed.schemaVersion.hasPrefix("1.5.") else {
            return nil
        }
        return parsed
    }
}
