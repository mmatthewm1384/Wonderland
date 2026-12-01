import Foundation

struct AttenuationPolicy: Equatable {
    var liveMonitorGain: Float = 0.0
    var isLiveMonitorMuted: Bool = true
    var archivePlaybackGain: Float = 0.25
    var isArchiveMuted: Bool = false

    var effectiveLiveMonitorVolume: Float {
        guard !isLiveMonitorMuted else { return 0.0 }
        let clamped = max(0.0, min(1.0, liveMonitorGain))
        return pow(clamped, 2.0)
    }

    var effectiveArchiveVolume: Float {
        guard !isArchiveMuted else { return 0.0 }
        let clamped = max(0.0, min(1.0, archivePlaybackGain))
        return pow(clamped, 2.0)
    }

    mutating func resetForArm() {
        isLiveMonitorMuted = true
        liveMonitorGain = 0.0
    }
}
