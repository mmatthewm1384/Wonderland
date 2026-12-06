import SwiftUI

public struct AuraVaultTrackItem: Identifiable, Equatable, Hashable {
    public let id: String
    public let url: URL
    public let fileName: String
    public let durationLabel: String
    public let assignedPadIndex: Int?

    public init(
        url: URL,
        durationLabel: String = "00:02",
        assignedPadIndex: Int? = nil
    ) {
        self.id = url.path
        self.url = url
        self.fileName = url.lastPathComponent
        self.durationLabel = durationLabel
        self.assignedPadIndex = assignedPadIndex
    }
}

public struct AuraSoundboardSectionView: View {
    public let bankTitle: String
    public let isRecordableBank: Bool
    public let pads: [AuraRoundPadModel]
    public let onRecordTap: (Int) -> Void
    public let onPlayTap: (Int) -> Void
    public let onCenterTap: (Int) -> Void

    public init(
        bankTitle: String,
        isRecordableBank: Bool,
        pads: [AuraRoundPadModel],
        onRecordTap: @escaping (Int) -> Void,
        onPlayTap: @escaping (Int) -> Void,
        onCenterTap: @escaping (Int) -> Void
    ) {
        self.bankTitle = bankTitle
        self.isRecordableBank = isRecordableBank
        self.pads = pads
        self.onRecordTap = onRecordTap
        self.onPlayTap = onPlayTap
        self.onCenterTap = onCenterTap
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(bankTitle.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.1)
                    .foregroundStyle(AuraPalette.neonCyan)

                Spacer()

                if isRecordableBank {
                    Text("UPPER REC • LOWER PLAY")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AuraPalette.focalCrimson)
                }
            }
            .padding(.horizontal, 14)

            AuraRoundPadGridView(
                pads: pads,
                showsRecordAndPlayControls: isRecordableBank,
                onRecordTap: onRecordTap,
                onPlayTap: onPlayTap,
                onCenterTap: onCenterTap
            )
        }
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AuraPalette.obsidianBase)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(AuraPalette.violetPulse.opacity(0.35), lineWidth: 1)
                )
        )
    }
}

public struct AuraVaultTracksSectionView: View {
    public let tracks: [AuraVaultTrackItem]
    public let playingTrackID: String?
    public let onRefresh: () -> Void
    public let onPlayTrack: (AuraVaultTrackItem) -> Void
    public let onDeleteTrack: (AuraVaultTrackItem) -> Void

    public init(
        tracks: [AuraVaultTrackItem],
        playingTrackID: String?,
        onRefresh: @escaping () -> Void,
        onPlayTrack: @escaping (AuraVaultTrackItem) -> Void,
        onDeleteTrack: @escaping (AuraVaultTrackItem) -> Void
    ) {
        self.tracks = tracks
        self.playingTrackID = playingTrackID
        self.onRefresh = onRefresh
        self.onPlayTrack = onPlayTrack
        self.onDeleteTrack = onDeleteTrack
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("AURAVAULT TRACKS (\(tracks.count))")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(AuraPalette.violetPulse)

                Spacer()

                Button(action: onRefresh) {
                    Text("Refresh")
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AuraPalette.neonCyan)
                }
                .buttonStyle(.plain)
            }

            if tracks.isEmpty {
                Text("No .caf tracks in vault")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(tracks) { track in
                        let isPlaying = playingTrackID == track.id
                        HStack(spacing: 12) {
                            Image(systemName: "waveform")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(AuraPalette.neonCyan)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.fileName)
                                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)

                                HStack(spacing: 8) {
                                    Text(track.durationLabel)
                                    if let padIdx = track.assignedPadIndex {
                                        Text("PAD \(padIdx + 1)")
                                            .foregroundStyle(AuraPalette.neonCyan)
                                    }
                                }
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                            }

                            Spacer()

                            Button(action: { onPlayTrack(track) }) {
                                Text(isPlaying ? "STOP" : "PLAY")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isPlaying ? AuraPalette.obsidianBase : AuraPalette.emeraldActive)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule()
                                            .fill(isPlaying ? AuraPalette.emeraldActive : AuraPalette.emeraldActive.opacity(0.12))
                                    )
                            }
                            .buttonStyle(.plain)

                            Button(role: .destructive, action: { onDeleteTrack(track) }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AuraPalette.focalCrimson)
                                    .padding(8)
                                    .background(
                                        Circle()
                                            .fill(AuraPalette.focalCrimson.opacity(0.14))
                                            .overlay(
                                                Circle()
                                                    .stroke(AuraPalette.focalCrimson.opacity(0.5), lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Delete \(track.fileName)")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AuraPalette.obsidianBase.opacity(0.75))
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                onDeleteTrack(track)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(AuraPalette.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(0.08), lineWidth: 1)
                )
        )
    }
}
