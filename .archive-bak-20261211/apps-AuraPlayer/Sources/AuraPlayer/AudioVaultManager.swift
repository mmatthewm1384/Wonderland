import Foundation

public struct AuraIndexRecord: Codable, Sendable, Equatable {
    public let recordedUtc: String
    public let schema: String
    public let tier: String
    public let trackId: String
    public let title: String
    public let audioPath: String
    public let sidecarPath: String
    public let sha256: String

    enum CodingKeys: String, CodingKey {
        case recordedUtc = "recorded_utc"
        case schema
        case tier
        case trackId = "track_id"
        case title
        case audioPath = "audio_path"
        case sidecarPath = "sidecar_path"
        case sha256
    }
}

public struct VaultTrackEntry: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let audioURL: URL
    public let sidecarURL: URL
    public let validationStatus: SidecarValidationStatus
    public let sha256Hex: String?
    public let indexRecord: AuraIndexRecord?
    public let isDuplicateSHA256: Bool
}

public struct AudioVaultManager: Sendable {
    public let directories: [URL]

    public init(directories: [URL]) {
        self.directories = directories
    }

    public static func parseIndex(at indexURL: URL) throws -> [AuraIndexRecord] {
        let content = try String(contentsOf: indexURL, encoding: .utf8)
        let decoder = JSONDecoder()
        var records: [AuraIndexRecord] = []

        for (idx, rawLine) in content.split(whereSeparator: \.isNewline).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            guard let data = line.data(using: .utf8) else { continue }
            do {
                var record = try decoder.decode(AuraIndexRecord.self, from: data)
                record = AuraIndexRecord(
                    recordedUtc: record.recordedUtc,
                    schema: record.schema,
                    tier: record.tier,
                    trackId: record.trackId,
                    title: record.title,
                    audioPath: record.audioPath,
                    sidecarPath: record.sidecarPath,
                    sha256: record.sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                )
                records.append(record)
            } catch {
                throw NSError(
                    domain: "AuraVaultManager",
                    code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Failed to parse aura_index.jsonl line \(idx + 1): \(error.localizedDescription)"]
                )
            }
        }
        return records
    }

    public static func findDuplicateSHA256(in records: [AuraIndexRecord]) -> [String: [AuraIndexRecord]] {
        var grouped: [String: [AuraIndexRecord]] = [:]
        for record in records where !record.sha256.isEmpty {
            grouped[record.sha256, default: []].append(record)
        }
        return grouped.filter { $0.value.count > 1 }
    }

    public func scanTracks(indexURL: URL? = nil) -> [VaultTrackEntry] {
        let fm = FileManager.default
        let indexedRecords: [AuraIndexRecord]
        if let indexURL, fm.fileExists(atPath: indexURL.path) {
            indexedRecords = (try? Self.parseIndex(at: indexURL)) ?? []
        } else {
            indexedRecords = []
        }

        let indexByAudioPath = Dictionary(
            indexedRecords.map { (URL(fileURLWithPath: $0.audioPath).standardizedFileURL.path, $0) },
            uniquingKeysWith: { _, latest in latest }
        )

        var entries: [VaultTrackEntry] = []
        var shaCounts: [String: Int] = [:]

        for dir in directories {
            guard let urls = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in urls where url.pathExtension.lowercased() == "m4a" {
                let stdPath = url.standardizedFileURL.path
                let sidecar = AuraSidecarVerifier.sidecarURL(forAudioURL: url)
                let status = AuraSidecarVerifier.validate(audioURL: url, sidecarURL: sidecar)
                let title = AuraSidecarVerifier.resolvedTitle(forAudioURL: url, status: status)

                let computedSha: String?
                switch status {
                case .verified(let s):
                    computedSha = s.sha256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                case .sidecarHashMismatch(_, let actual, _):
                    computedSha = actual.lowercased()
                case .missingSidecar, .malformedSidecar:
                    computedSha = try? AuraSidecarVerifier.sha256Hex(forFileAt: url).lowercased()
                }

                if let sha = computedSha, !sha.isEmpty {
                    shaCounts[sha, default: 0] += 1
                }

                let id = "\(dir.lastPathComponent)::\(url.deletingPathExtension().lastPathComponent)"
                entries.append(VaultTrackEntry(
                    id: id,
                    title: title,
                    audioURL: url,
                    sidecarURL: sidecar,
                    validationStatus: status,
                    sha256Hex: computedSha,
                    indexRecord: indexByAudioPath[stdPath],
                    isDuplicateSHA256: false
                ))
            }
        }

        return entries.map { entry in
            let isDup = (entry.sha256Hex.flatMap { shaCounts[$0] } ?? 0) > 1
            return VaultTrackEntry(
                id: entry.id,
                title: entry.title,
                audioURL: entry.audioURL,
                sidecarURL: entry.sidecarURL,
                validationStatus: entry.validationStatus,
                sha256Hex: entry.sha256Hex,
                indexRecord: entry.indexRecord,
                isDuplicateSHA256: isDup
            )
        }
    }
}
