import AVFoundation
import CryptoKit
import Foundation
import SwiftData

enum AudioVaultError: Error, LocalizedError {
    case securityScopeDenied
    case unreadableAudioFile

    var errorDescription: String? {
        switch self {
        case .securityScopeDenied: return "Could not access selected file permission."
        case .unreadableAudioFile: return "Audio file format or header is unreadable."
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

    func importFiles(urls: [URL], context: ModelContext) async throws -> [AudioTrack] {
        var imported: [AudioTrack] = []

        for sourceURL in urls {
            let scoped = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if scoped { sourceURL.stopAccessingSecurityScopedResource() }
            }

            let data = try Data(contentsOf: sourceURL, options: .mappedIfSafe)
            let digest = SHA256.hash(data: data)
            let hex = digest.map { String(format: "%02x", $0) }.joined()

            let ext = sourceURL.pathExtension.isEmpty ? "m4a" : sourceURL.pathExtension.lowercased()
            let fileName = "\(hex).\(ext)"
            let destURL = vaultDirectory.appendingPathComponent(fileName)

            if !fileManager.fileExists(atPath: destURL.path) {
                try data.write(to: destURL, options: .atomic)
            }

            let descriptor = FetchDescriptor<AudioTrack>(predicate: #Predicate { $0.sha256 == hex })
            if let existing = try context.fetch(descriptor).first {
                imported.append(existing)
                continue
            }

            let metadata = await extractMetadata(from: destURL, fallbackTitle: sourceURL.deletingPathExtension().lastPathComponent)
            let track = AudioTrack(
                sha256: hex,
                relativePath: fileName,
                title: metadata.title,
                artist: metadata.artist,
                album: metadata.album,
                durationSeconds: metadata.duration,
                sampleRate: metadata.sampleRate,
                channelCount: metadata.channels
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
