import Foundation
import SwiftData

@Model
final class AudioTrack {
    @Attribute(.unique) var sha256: String
    var relativePath: String
    var sidecarRelativePath: String?
    var title: String
    var artist: String
    var album: String
    var durationSeconds: Double
    var sampleRate: Double
    var channelCount: Int
    var tier: String
    var bitrate: String?
    var peakDbfs: Double?
    var inputILufs: Double?
    var computedGainDb: Double?
    var tags: [String]
    var dateAdded: Date
    var playCount: Int
    var lastPlayedAt: Date?

    @Relationship(inverse: \AudioPlaylist.tracks)
    var playlists: [AudioPlaylist] = []

    init(
        sha256: String,
        relativePath: String,
        sidecarRelativePath: String? = nil,
        title: String,
        artist: String = "Unknown Artist",
        album: String = "Single",
        durationSeconds: Double = 0,
        sampleRate: Double = 48000,
        channelCount: Int = 2,
        tier: String = "manual",
        bitrate: String? = nil,
        peakDbfs: Double? = nil,
        inputILufs: Double? = nil,
        computedGainDb: Double? = nil,
        tags: [String] = [],
        dateAdded: Date = .now,
        playCount: Int = 0,
        lastPlayedAt: Date? = nil
    ) {
        self.sha256 = sha256
        self.relativePath = relativePath
        self.sidecarRelativePath = sidecarRelativePath
        self.title = title
        self.artist = artist
        self.album = album
        self.durationSeconds = durationSeconds
        self.sampleRate = sampleRate
        self.channelCount = channelCount
        self.tier = tier
        self.bitrate = bitrate
        self.peakDbfs = peakDbfs
        self.inputILufs = inputILufs
        self.computedGainDb = computedGainDb
        self.tags = tags
        self.dateAdded = dateAdded
        self.playCount = playCount
        self.lastPlayedAt = lastPlayedAt
    }
}

@Model
final class AudioPlaylist {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var tracks: [AudioTrack] = []

    init(name: String, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.createdAt = createdAt
    }
}
