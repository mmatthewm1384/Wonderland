import SwiftUI

public struct AuraCatalogTrack: Identifiable, Equatable, Hashable {
    public let id: String
    public let url: URL
    public let title: String
    public let subtitle: String
    public let formatBadge: String
    public let durationSeconds: TimeInterval
    public let binauralProfileTag: String?

    public init(
        url: URL,
        title: String? = nil,
        subtitle: String = "AURA VAULT • LOSSLESS",
        formatBadge: String = "24-BIT / 44.1 KHZ",
        durationSeconds: TimeInterval = 0,
        binauralProfileTag: String? = nil
    ) {
        self.id = url.path
        self.url = url
        self.title = title ?? url.deletingPathExtension().lastPathComponent
        self.subtitle = subtitle
        self.formatBadge = formatBadge
        self.durationSeconds = durationSeconds
        self.binauralProfileTag = binauralProfileTag
    }

    public var formattedDuration: String {
        let total = max(0, Int(durationSeconds.rounded()))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

public struct AuraLuxuryCatalogView: View {
    public let tracks: [AuraCatalogTrack]
    public let activeTrackID: String?
    public let isPlaying: Bool
    public let onSelectTrack: (AuraCatalogTrack) -> Void
    public let onDeleteTrack: (AuraCatalogTrack) -> Void
    public let onRefresh: () -> Void

    @State private var searchText: String = ""

    public init(
        tracks: [AuraCatalogTrack],
        activeTrackID: String?,
        isPlaying: Bool,
        onSelectTrack: @escaping (AuraCatalogTrack) -> Void,
        onDeleteTrack: @escaping (AuraCatalogTrack) -> Void,
        onRefresh: @escaping () -> Void
    ) {
        self.tracks = tracks
        self.activeTrackID = activeTrackID
        self.isPlaying = isPlaying
        self.onSelectTrack = onSelectTrack
        self.onDeleteTrack = onDeleteTrack
        self.onRefresh = onRefresh
    }

    private var filteredTracks: [AuraCatalogTrack] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return tracks }
        return tracks.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.subtitle.localizedCaseInsensitiveContains(query)
                || ($0.binauralProfileTag?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            catalogHeader
            searchField

            if filteredTracks.isEmpty {
                emptyCatalogState
            } else {
                LazyVStack(spacing: 1) {
                    ForEach(filteredTracks) { track in
                        let isCurrent = track.id == activeTrackID
                        AuraLuxuryTrackRow(
                            track: track,
                            isCurrent: isCurrent,
                            isPlaying: isCurrent && isPlaying,
                            onTap: { onSelectTrack(track) },
                            onDelete: { onDeleteTrack(track) }
                        )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(AuraPalette.obsidianBase)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    AuraPalette.focalCrimson.opacity(0.45),
                                    .white.opacity(0.06),
                                    AuraPalette.neonCyan.opacity(0.25)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
        )
    }

    private var catalogHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text("AURA ARCHIVE")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundStyle(AuraPalette.focalCrimson)

                Text("Master Catalog")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(.white)
            }

            Spacer()

            Text("\(filteredTracks.count)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(AuraPalette.neonCyan)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(AuraPalette.surfaceElevated)
                        .overlay(Capsule().stroke(AuraPalette.neonCyan.opacity(0.35), lineWidth: 1))
                )

            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(8)
                    .background(Circle().fill(AuraPalette.surfaceElevated))
            }
            .buttonStyle(.plain)
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.45))

            TextField("Filter compositions or mind states", text: $searchText)
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(.white)
                .tint(AuraPalette.focalCrimson)

            if !searchText.isEmpty {
                Button(action: { searchText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AuraPalette.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(.white.opacity(0.07), lineWidth: 1)
                )
        )
    }

    private var emptyCatalogState: some View {
        VStack(spacing: 6) {
            Text("NO COMPOSITIONS FOUND")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.5))
            Text("Record a pad or add audio files to AuraVault.")
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundStyle(.white.opacity(0.35))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AuraPalette.surfaceElevated.opacity(0.6))
        )
    }
}

private struct AuraLuxuryTrackRow: View {
    let track: AuraCatalogTrack
    let isCurrent: Bool
    let isPlaying: Bool
    let onTap: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isCurrent ? AuraPalette.focalCrimson.opacity(0.22) : AuraPalette.obsidianBase)
                            .frame(width: 40, height: 40)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(
                                        isCurrent ? AuraPalette.focalCrimson : .white.opacity(0.08),
                                        lineWidth: 1
                                    )
                            )

                        Image(systemName: isPlaying ? "waveform" : (isCurrent ? "pause.fill" : "play.fill"))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(isCurrent ? AuraPalette.focalCrimson : .white.opacity(0.8))
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(isCurrent ? .white : .white.opacity(0.9))
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text(track.formatBadge)
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.45))

                            if let tag = track.binauralProfileTag {
                                Text("• \(tag.uppercased())")
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(AuraPalette.neonCyan)
                            }
                        }
                    }

                    Spacer()

                    Text(track.formattedDuration)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(isCurrent ? AuraPalette.emeraldActive : .white.opacity(0.5))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(7)
                    .background(Circle().fill(AuraPalette.obsidianBase.opacity(0.85)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isCurrent ? AuraPalette.surfaceElevated : AuraPalette.surfaceElevated.opacity(0.62))
    }
}

public struct AuraLuxuryTransportBar: View {
    public let currentTrack: AuraCatalogTrack?
    public let isPlaying: Bool
    public let currentTime: TimeInterval
    public let duration: TimeInterval
    public let binauralOffsetHz: Double
    public let isBinauralActive: Bool
    public let onTogglePlayPause: () -> Void
    public let onPrevious: () -> Void
    public let onNext: () -> Void
    public let onSeek: (TimeInterval) -> Void
    public let onToggleBinaural: () -> Void
    public let onChokeAll: () -> Void

    public init(
        currentTrack: AuraCatalogTrack?,
        isPlaying: Bool,
        currentTime: TimeInterval,
        duration: TimeInterval,
        binauralOffsetHz: Double,
        isBinauralActive: Bool,
        onTogglePlayPause: @escaping () -> Void,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onSeek: @escaping (TimeInterval) -> Void,
        onToggleBinaural: @escaping () -> Void,
        onChokeAll: @escaping () -> Void
    ) {
        self.currentTrack = currentTrack
        self.isPlaying = isPlaying
        self.currentTime = currentTime
        self.duration = duration
        self.binauralOffsetHz = binauralOffsetHz
        self.isBinauralActive = isBinauralActive
        self.onTogglePlayPause = onTogglePlayPause
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onSeek = onSeek
        self.onToggleBinaural = onToggleBinaural
        self.onChokeAll = onChokeAll
    }

    private var safeDuration: TimeInterval { max(1.0, duration) }

    public var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(currentTrack?.title ?? "AURA STANDBY")
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text(currentTrack?.subtitle ?? "SELECT A TRACK OR PAD")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.5))

                        Button(action: onToggleBinaural) {
                            Text(String(format: "Δ %.1f HZ", binauralOffsetHz))
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(isBinauralActive ? AuraPalette.obsidianBase : AuraPalette.neonCyan)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(isBinauralActive ? AuraPalette.neonCyan : AuraPalette.neonCyan.opacity(0.14))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                Button(action: onChokeAll) {
                    Text("CHOKE")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(AuraPalette.focalCrimson)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(AuraPalette.surfaceElevated)
                                .overlay(
                                    Capsule()
                                        .stroke(AuraPalette.focalCrimson.opacity(0.75), lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 4) {
                Slider(
                    value: Binding(
                        get: { min(max(0, currentTime), safeDuration) },
                        set: { onSeek($0) }
                    ),
                    in: 0...safeDuration
                )
                .tint(AuraPalette.focalCrimson)

                HStack {
                    Text(formatTimestamp(currentTime))
                    Spacer()
                    Text("-" + formatTimestamp(max(0, duration - currentTime)))
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
            }

            HStack(spacing: 32) {
                Button(action: onPrevious) {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .buttonStyle(.plain)

                Button(action: onTogglePlayPause) {
                    ZStack {
                        Circle()
                            .fill(AuraPalette.focalCrimson)
                            .frame(width: 52, height: 52)
                            .shadow(color: AuraPalette.focalCrimson.opacity(0.55), radius: 12)

                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: isPlaying ? 0 : 1.5)
                    }
                }
                .buttonStyle(.plain)

                Button(action: onNext) {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(AuraPalette.obsidianBase.opacity(0.96))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    AuraPalette.focalCrimson.opacity(0.65),
                                    AuraPalette.violetPulse.opacity(0.35),
                                    AuraPalette.neonCyan.opacity(0.35)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            lineWidth: 1
                        )
                )
        )
    }

    private func formatTimestamp(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
