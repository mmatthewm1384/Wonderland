import AVFoundation
import CryptoKit
import Foundation

import SwiftData

// >>> AURA_VAULT_TITLE_FALLBACK_V15_BEGIN
extension AudioVaultManager {
    /// Resolves a display title when index or metadata titles are nil or whitespace.
    static func resolvedTrackTitle(
        indexTitle: String?,
        metadataTitle: String? = nil,
        fileURL: URL
    ) -> String {
        for candidate in [indexTitle, metadataTitle] {
            if let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
               !trimmed.isEmpty {
                return trimmed
            }
        }

        let stem = fileURL.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return stem.isEmpty ? fileURL.lastPathComponent : stem
    }

    /// Validates a v1.5.* sidecar adjacent to `audioURL` (or at `sidecarURL`) using `AuraSidecarV15Validator`.
    func validateSidecarV15(
        audioURL: URL,
        sidecarURL: URL? = nil,
        fileManager: FileManager = .default
    ) throws {
        let resolvedSidecarURL = sidecarURL
            ?? audioURL.deletingPathExtension().appendingPathExtension("json")

        guard fileManager.fileExists(atPath: resolvedSidecarURL.path) else {
            return
        }

        guard fileManager.fileExists(atPath: audioURL.path) else {
            throw AudioVaultError.fileNotFound(audioURL.path)
        }

        let validator = AuraSidecarV15Validator()
        _ = try validator.validate(audioURL: audioURL, sidecarURL: resolvedSidecarURL)
    }
}
// <<< AURA_VAULT_TITLE_FALLBACK_V15_END


enum AudioVaultError: Error, LocalizedError {
    case securityScopeDenied
    case fileNotFound(String)
    case unreadableAudioFile
    case sidecarHashMismatch(expected: String, actual: String)

    var errorDescription: String? {
        switch self {
        case .securityScopeDenied:
            return "Could not access selected file permission."
        case let .fileNotFound(filePath):
            return "Audio file not found at path: \(filePath)"
        case .unreadableAudioFile:
            return "Audio file format or header is unreadable."
        case let .sidecarHashMismatch(expected, actual):
            return "Sidecar output_sha256 mismatch (expected \(expected.prefix(12))..., got \(actual.prefix(12))...)."
        }
    }
}

@MainActor
final class AudioVaultManager {
    private let fileManager = FileManager.default

    var vaultDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("AuraVault/Audio", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func resolveURL(for track: AudioTrack) -> URL {
        vaultDirectory.appendingPathComponent(track.relativePath)
    }

    func resolveSidecarURL(for track: AudioTrack) -> URL? {
        guard let rel = track.sidecarRelativePath else { return nil }
        let url = vaultDirectory.appendingPathComponent(rel)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func importFiles(urls: [URL], context: ModelContext) async throws -> [AudioTrack] {
        var expandedURLs: [URL] = []

        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }

            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
                if let children = try? fileManager.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles]
                ) {
                    expandedURLs.append(contentsOf: children)
                }
            } else {
                expandedURLs.append(url)
            }
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        var sidecarsByStem: [String: AuraSidecarV15] = [:]
        var rawSidecarDataByStem: [String: Data] = [:]

        for url in expandedURLs where url.pathExtension.lowercased() == "json" {
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            if let data = try? Data(contentsOf: url, options: .mappedIfSafe),
               let parsed = try? decoder.decode(AuraSidecarV15.self, from: data),
               parsed.schemaVersion.hasPrefix("1.5.") {
                let stem = url.deletingPathExtension().lastPathComponent
                sidecarsByStem[stem] = parsed
                rawSidecarDataByStem[stem] = data
            }
        }

        let audioURLs = expandedURLs.filter { $0.pathExtension.lowercased() != "json" }
        var imported: [AudioTrack] = []

        for sourceURL in audioURLs {
            let scoped = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if scoped { sourceURL.stopAccessingSecurityScopedResource() }
            }

            let data = try Data(contentsOf: sourceURL, options: .mappedIfSafe)
            let digest = SHA256.hash(data: data)
            let hex = digest.map { String(format: "%02x", $0) }.joined()

            let stem = sourceURL.deletingPathExtension().lastPathComponent
            let adjacentJSON = sourceURL.deletingPathExtension().appendingPathExtension("json")
            var loadedAdjacentData: Data?
            let loadedAdjacent: AuraSidecarV15? = {
                guard fileManager.fileExists(atPath: adjacentJSON.path),
                      let raw = try? Data(contentsOf: adjacentJSON, options: .mappedIfSafe),
                      let parsed = try? decoder.decode(AuraSidecarV15.self, from: raw),
                      parsed.schemaVersion.hasPrefix("1.5.") else {
                    return nil
                }
                loadedAdjacentData = raw
                return parsed
            }()
            let sidecar = sidecarsByStem[stem] ?? loadedAdjacent

            let resolvedSidecarHash = [sidecar?.outputSha256, sidecar?.sha256]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .first(where: { !$0.isEmpty })
            if let expectedHash = resolvedSidecarHash,
               expectedHash != hex.lowercased() {
                throw AudioVaultError.sidecarHashMismatch(expected: expectedHash, actual: hex)
            }

            let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension.lowercased()
            let fileName = "\(hex).\(ext)"
            let destURL = vaultDirectory.appendingPathComponent(fileName)

            if !fileManager.fileExists(atPath: destURL.path) {
                try data.write(to: destURL, options: .atomic)
            }
            try validateSidecarIfPresent(for: destURL)

            var storedSidecarName: String?
            if let sidecar {
                let jsonName = "\(hex).json"
                let jsonDestURL = vaultDirectory.appendingPathComponent(jsonName)
                if let pickedData = rawSidecarDataByStem[stem] ?? loadedAdjacentData {
                    try? pickedData.write(to: jsonDestURL, options: .atomic)
                    storedSidecarName = jsonName
                } else {
                    let adjacentURL = sourceURL.deletingPathExtension().appendingPathExtension("json")
                    let adjScoped = adjacentURL.startAccessingSecurityScopedResource()
                    defer {
                        if adjScoped { adjacentURL.stopAccessingSecurityScopedResource() }
                    }
                    if let adjData = try? Data(contentsOf: adjacentURL, options: .mappedIfSafe) {
                        try? adjData.write(to: jsonDestURL, options: .atomic)
                        storedSidecarName = jsonName
                    } else if let encoded = try? JSONEncoder().encode(sidecar) {
                        try? encoded.write(to: jsonDestURL, options: .atomic)
                        storedSidecarName = jsonName
                    }
                }
            }

            let descriptor = FetchDescriptor<AudioTrack>(predicate: #Predicate { $0.sha256 == hex })
            if let existing = try context.fetch(descriptor).first {
                if existing.sidecarRelativePath == nil, let storedSidecarName {
                    existing.sidecarRelativePath = storedSidecarName
                }
                if existing.tier == "manual", let sidecarTier = sidecar?.tier, !sidecarTier.isEmpty {
                    existing.tier = sidecarTier
                }
                if existing.peakDbfs == nil, let peak = sidecar?.stream?.peakDbfs {
                    existing.peakDbfs = peak
                }
                if existing.inputILufs == nil, let inputI = sidecar?.measured?.inputILufs {
                    existing.inputILufs = inputI
                }
                if existing.computedGainDb == nil, let gainDb = sidecar?.gain?.computedGainDb {
                    existing.computedGainDb = gainDb
                }
                if existing.bitrate == nil, let br = sidecar?.stream?.bitrate {
                    existing.bitrate = br
                }
                imported.append(existing)
                continue
            }

            let fallbackTitle = sourceURL.deletingPathExtension().lastPathComponent
            let extracted = await extractMetadata(from: destURL, fallbackTitle: fallbackTitle)

            let sidecarTitle = sidecar?.metadata?.title?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sidecarArtist = sidecar?.metadata?.artist?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sidecarAlbum = sidecar?.metadata?.album?.trimmingCharacters(in: .whitespacesAndNewlines)

            var autoTags: [String] = []
            if let tier = sidecar?.tier, !tier.isEmpty {
                autoTags.append(tier)
            }
            if sidecar?.dsp?.auraRuntimeOutputMode == "mono_enforced" {
                autoTags.append("mono_enforced")
            }

            let track = AudioTrack(
                sha256: hex,
                relativePath: fileName,
                sidecarRelativePath: storedSidecarName,
// >>> AURA_VAULT_TITLE_WIRE_V15_BEGIN
                title: AudioVaultManager.resolvedTrackTitle(
                    indexTitle: nil,
                    metadataTitle: (sidecarTitle?.isEmpty == false ? sidecarTitle : extracted.title),
                    fileURL: sourceURL
                ),
// <<< AURA_VAULT_TITLE_WIRE_V15_END
                artist: (sidecarArtist?.isEmpty == false ? sidecarArtist! : extracted.artist),
                album: (sidecarAlbum?.isEmpty == false ? sidecarAlbum! : extracted.album),
                durationSeconds: sidecar?.stream?.durationSec ?? extracted.duration,
                sampleRate: sidecar?.stream?.sampleRateHz ?? extracted.sampleRate,
                channelCount: sidecar?.stream?.channels ?? extracted.channels,
                tier: sidecar?.tier ?? "manual",
                bitrate: sidecar?.stream?.bitrate,
                peakDbfs: sidecar?.stream?.peakDbfs,
                inputILufs: sidecar?.measured?.inputILufs,
                computedGainDb: sidecar?.gain?.computedGainDb,
                tags: autoTags
            )
            context.insert(track)
            imported.append(track)
        }

        try context.save()
        return imported
    }

    private func extractMetadata(from url: URL, fallbackTitle: String) async -> (
        title: String, artist: String, album: String, duration: Double, sampleRate: Double, channels: Int
    ) {
        let asset = AVURLAsset(url: url)
        var title = fallbackTitle
        var artist = "Unknown Artist"
        var album = "Single"
        var durationSeconds = 0.0
        var sampleRate = 48000.0
        var channels = 2

        if let dur = try? await asset.load(.duration) {
            durationSeconds = CMTimeGetSeconds(dur).isFinite ? CMTimeGetSeconds(dur) : 0.0
        }

        if let items = try? await asset.load(.commonMetadata) {
            for item in items {
                guard let key = item.commonKey else { continue }
                if key == .commonKeyTitle, let val = try? await item.load(.stringValue), !val.isEmpty {
                    title = val
                } else if key == .commonKeyArtist, let val = try? await item.load(.stringValue), !val.isEmpty {
                    artist = val
                } else if key == .commonKeyAlbumName, let val = try? await item.load(.stringValue), !val.isEmpty {
                    album = val
                }
            }
        }

        if let audioFile = try? AVAudioFile(forReading: url) {
            sampleRate = audioFile.fileFormat.sampleRate
            channels = Int(audioFile.fileFormat.channelCount)
        }

        return (title, artist, album, durationSeconds, sampleRate, channels)
    }
}

// --- AURA_SIDECAR_V15_WIRING_START ---
private extension AudioVaultManager {
    func validateSidecarIfPresent(for audioURL: URL) throws {
        let sidecarURL = audioURL.deletingPathExtension().appendingPathExtension("json")
        guard FileManager.default.fileExists(atPath: sidecarURL.path) else { return }
        let validator = AuraSidecarV15Validator()
        _ = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
    }

}

extension AudioVaultManager {
    func sidecarURLs(forAudioURL audioURL: URL) -> [URL] {
        let stemURL = audioURL.deletingPathExtension()
        return [
            stemURL.appendingPathExtension("aura.json"),
            stemURL.appendingPathExtension("json")
        ]
    }

    @MainActor
    func deleteVaultTrack(
        at fileURL: URL,
        activePlayingURL: URL?,
        stopPlayback: () -> Void
    ) throws -> [URL] {
        let targetCanonical = fileURL.standardizedFileURL

        if activePlayingURL?.standardizedFileURL == targetCanonical {
            stopPlayback()
        }

        if fileManager.fileExists(atPath: targetCanonical.path) {
            try fileManager.removeItem(at: targetCanonical)
        }

        for sidecar in sidecarURLs(forAudioURL: targetCanonical) {
            if fileManager.fileExists(atPath: sidecar.path) {
                try? fileManager.removeItem(at: sidecar)
            }
        }
        let exts: Set<String> = ["caf", "m4a", "wav", "aiff", "mp3"]
        let targetDir = targetCanonical.deletingLastPathComponent()
        let remaining = ((try? fileManager.contentsOfDirectory(
            at: targetDir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? [])
            .filter { exts.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        return remaining
    }
}
