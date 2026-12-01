import Foundation
import AVFoundation
import CryptoKit

struct VoiceCrystal: Identifiable, Codable, Equatable {
    let id: UUID
    let createdAt: Date
    let endedAt: Date
    let duration: TimeInterval
    let peakDBFS: Float
    let sampleRate: Double
    let fileName: String
    let sha256Hex: String
    let transcript: String
}

@MainActor
final class CrystalVaultStore: NSObject, ObservableObject {
    @Published private(set) var crystals: [VoiceCrystal] = []
    @Published private(set) var playingCrystalID: UUID?
    @Published private(set) var lastErrorMessage: String?

    private let fileManager = FileManager.default
    private var audioPlayer: AVAudioPlayer?
    private var currentPlaybackPolicy: AttenuationPolicy = AttenuationPolicy()

    private var documentsURL: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var manifestURL: URL {
        documentsURL.appendingPathComponent("acoustic_veil_manifest.json")
    }

    override init() {
        super.init()
        loadManifest()
    }

    func fileURL(for crystal: VoiceCrystal) -> URL {
        documentsURL.appendingPathComponent(crystal.fileName)
    }

    @discardableResult
    func seal(segment: CapturedAudioSegment, transcript: String) -> VoiceCrystal? {
        let duration = max(0.0, segment.endedAt.timeIntervalSince(segment.startedAt))
        guard !segment.samples.isEmpty, duration >= 0.25 else {
            return nil
        }

        let id = UUID()
        let stamp = Int(segment.startedAt.timeIntervalSince1970)
        let suffix = id.uuidString.prefix(6).lowercased()
        let finalFileName = "veil_\(stamp)_\(suffix).wav"
        let tempURL = documentsURL.appendingPathComponent(".\(finalFileName).tmp")
        let finalURL = documentsURL.appendingPathComponent(finalFileName)

        do {
            try write16BitMonoWAV(samples: segment.samples, sampleRate: segment.sampleRate, to: tempURL)
            if fileManager.fileExists(atPath: finalURL.path) {
                try fileManager.removeItem(at: finalURL)
            }
            try fileManager.moveItem(at: tempURL, to: finalURL)

            let digestHex = try computeSHA256Hex(of: finalURL)
            let crystal = VoiceCrystal(
                id: id,
                createdAt: segment.startedAt,
                endedAt: segment.endedAt,
                duration: duration,
                peakDBFS: segment.peakDBFS,
                sampleRate: segment.sampleRate,
                fileName: finalFileName,
                sha256Hex: digestHex,
                transcript: transcript
            )

            crystals.insert(crystal, at: 0)
            try persistManifest()
            lastErrorMessage = nil
            return crystal
        } catch {
            try? fileManager.removeItem(at: tempURL)
            lastErrorMessage = "SEAL FAILED: \(error.localizedDescription)"
            return nil
        }
    }

    func togglePlayback(for crystal: VoiceCrystal, policy: AttenuationPolicy) {
        currentPlaybackPolicy = policy
        if playingCrystalID == crystal.id {
            stopPlayback()
            return
        }

        stopPlayback()
        let url = fileURL(for: crystal)
        guard fileManager.fileExists(atPath: url.path) else {
            lastErrorMessage = "MISSING WAV: \(crystal.fileName)"
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = policy.effectiveArchiveVolume
            player.prepareToPlay()
            player.play()
            audioPlayer = player
            playingCrystalID = crystal.id
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "PLAYBACK FAILED: \(error.localizedDescription)"
        }
    }

    func applyAttenuation(policy: AttenuationPolicy) {
        currentPlaybackPolicy = policy
        audioPlayer?.volume = policy.effectiveArchiveVolume
    }

    func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingCrystalID = nil
    }

    func delete(_ crystal: VoiceCrystal) {
        if playingCrystalID == crystal.id {
            stopPlayback()
        }
        let url = fileURL(for: crystal)
        if fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
        crystals.removeAll { $0.id == crystal.id }
        try? persistManifest()
    }

    private func write16BitMonoWAV(samples: [Float], sampleRate: Double, to url: URL) throws {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: true
        ),
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
        let int16Channel = buffer.int16ChannelData?[0] else {
            throw NSError(domain: "AcousticVeil.WAV", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid PCM16 buffer format"])
        }

        buffer.frameLength = AVAudioFrameCount(samples.count)
        for index in 0..<samples.count {
            let clamped = max(-1.0, min(1.0, samples[index]))
            int16Channel[index] = Int16(clamped * Float(Int16.max))
        }

        let audioFile = try AVAudioFile(
            forWriting: url,
            settings: format.settings,
            commonFormat: .pcmFormatInt16,
            interleaved: true
        )
        try audioFile.write(from: buffer)
    }

    private func computeSHA256Hex(of url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func persistManifest() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(crystals)
        try data.write(to: manifestURL, options: .atomic)
    }

    private func loadManifest() {
        guard fileManager.fileExists(atPath: manifestURL.path) else {
            crystals = []
            return
        }
        do {
            let data = try Data(contentsOf: manifestURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            crystals = try decoder.decode([VoiceCrystal].self, from: data)
        } catch {
            let backupURL = documentsURL.appendingPathComponent("acoustic_veil_manifest.corrupt.\(Int(Date().timeIntervalSince1970)).json")
            try? fileManager.moveItem(at: manifestURL, to: backupURL)
            crystals = []
            lastErrorMessage = "MANIFEST RECOVERED TO BACKUP"
        }
    }
}

extension CrystalVaultStore: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.audioPlayer = nil
            self.playingCrystalID = nil
        }
    }
}
