import SwiftUI

@MainActor
public final class AuraPlayerScreenState: ObservableObject {
    @Published public var bankTitle: String = "Sirens & Novelty"
    @Published public var isRecordableBank: Bool = false
    @Published public var roundPads: [AuraRoundPadModel] = []
    @Published public var vaultTracks: [AuraVaultTrackItem] = []
    @Published public var catalogTracks: [AuraCatalogTrack] = []
    @Published public var playingVaultTrackID: String?
    @Published public var activeCatalogTrackID: String?
    @Published public var isTransportPlaying: Bool = false
    @Published public var currentTime: TimeInterval = 0
    @Published public var duration: TimeInterval = 1
    @Published public var binauralOffsetHz: Double = 6.0
    @Published public var isBinauralActive: Bool = true

    private let vaultDirectory: URL

    public init(vaultDirectory: URL? = nil) {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        self.vaultDirectory = vaultDirectory ?? docs.appendingPathComponent("Soundboard", isDirectory: true)
        loadDefaultPads()
        reloadVaultAndCatalog()
    }

    public func loadDefaultPads() {
        roundPads = (0..<16).map { idx in
            AuraRoundPadModel(
                id: idx,
                title: "PAD \(idx + 1)",
                subtitle: isRecordableBank ? "REC/PLAY" : "SYNTH",
                isPlaying: false,
                isRecording: false,
                hasAudio: true
            )
        }
    }

    public func reloadVaultAndCatalog() {
        let fm = FileManager.default
        try? fm.createDirectory(at: vaultDirectory, withIntermediateDirectories: true)
        let urls = ((try? fm.contentsOfDirectory(
            at: vaultDirectory,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? [])
            .filter { $0.pathExtension.lowercased() == "caf" || $0.pathExtension.lowercased() == "wav" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

        vaultTracks = urls.map { url in
            let padMatch = parsePadIndex(from: url.lastPathComponent)
            return AuraVaultTrackItem(url: url, durationLabel: "00:02", assignedPadIndex: padMatch)
        }

        catalogTracks = urls.map { url in
            AuraCatalogTrack(
                url: url,
                subtitle: "AURA VAULT • LOCAL",
                formatBadge: url.pathExtension.uppercased() + " • 44.1 KHZ",
                durationSeconds: 2.0,
                binauralProfileTag: isBinauralActive ? String(format: "Δ %.1f HZ", binauralOffsetHz) : nil
            )
        }
    }

    public func deleteFile(at url: URL) {
        if playingVaultTrackID == url.path { playingVaultTrackID = nil }
        if activeCatalogTrackID == url.path {
            activeCatalogTrackID = nil
            isTransportPlaying = false
            currentTime = 0
        }
        try? FileManager.default.removeItem(at: url)
        reloadVaultAndCatalog()
    }

    public func selectCatalogTrack(_ track: AuraCatalogTrack) {
        if activeCatalogTrackID == track.id {
            isTransportPlaying.toggle()
        } else {
            activeCatalogTrackID = track.id
            currentTime = 0
            duration = max(1.0, track.durationSeconds)
            isTransportPlaying = true
        }
    }

    public func stepTrack(delta: Int) {
        guard !catalogTracks.isEmpty else { return }
        let currentIdx = catalogTracks.firstIndex { $0.id == activeCatalogTrackID } ?? 0
        let nextIdx = (currentIdx + delta + catalogTracks.count) % catalogTracks.count
        let nextTrack = catalogTracks[nextIdx]
        activeCatalogTrackID = nextTrack.id
        currentTime = 0
        duration = max(1.0, nextTrack.durationSeconds)
        isTransportPlaying = true
    }

    public func chokeAll() {
        isTransportPlaying = false
        playingVaultTrackID = nil
        currentTime = 0
        for i in roundPads.indices {
            roundPads[i].isPlaying = false
            roundPads[i].isRecording = false
        }
    }

    private func parsePadIndex(from filename: String) -> Int? {
        let base = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent
        guard let lastToken = base.split(separator: "_").last, let num = Int(lastToken) else {
            return nil
        }
        return (0..<16).contains(num) ? num : nil
    }
}

public struct AuraMainContentView: View {
    @StateObject private var state = AuraPlayerScreenState()
    public let onTriggerPad: (Int) -> Void
    public let onToggleRecordPad: (Int) -> Void

    public init(
        onTriggerPad: @escaping (Int) -> Void = { _ in },
        onToggleRecordPad: @escaping (Int) -> Void = { _ in }
    ) {
        self.onTriggerPad = onTriggerPad
        self.onToggleRecordPad = onToggleRecordPad
    }

    private var currentCatalogTrack: AuraCatalogTrack? {
        state.catalogTracks.first { $0.id == state.activeCatalogTrackID }
    }

    public var body: some View {
        ZStack {
            AuraPalette.obsidianBase.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    bankModeToggle

                    AuraSoundboardSectionView(
                        bankTitle: state.bankTitle,
                        isRecordableBank: state.isRecordableBank,
                        pads: state.roundPads,
                        onRecordTap: { id in
                            if id < state.roundPads.count {
                                state.roundPads[id].isRecording.toggle()
                            }
                            onToggleRecordPad(id)
                            state.reloadVaultAndCatalog()
                        },
                        onPlayTap: { id in
                            if id < state.roundPads.count {
                                state.roundPads[id].isPlaying = true
                            }
                            onTriggerPad(id)
                        },
                        onCenterTap: { id in
                            if id < state.roundPads.count {
                                state.roundPads[id].isPlaying = true
                            }
                            onTriggerPad(id)
                        }
                    )

                    AuraVaultTracksSectionView(
                        tracks: state.vaultTracks,
                        playingTrackID: state.playingVaultTrackID,
                        onRefresh: { state.reloadVaultAndCatalog() },
                        onPlayTrack: { track in
                            if state.playingVaultTrackID == track.id {
                                state.playingVaultTrackID = nil
                            } else {
                                state.playingVaultTrackID = track.id
                                if let padIdx = track.assignedPadIndex {
                                    onTriggerPad(padIdx)
                                }
                            }
                        },
                        onDeleteTrack: { track in
                            state.deleteFile(at: track.url)
                        }
                    )

                    AuraLuxuryCatalogView(
                        tracks: state.catalogTracks,
                        activeTrackID: state.activeCatalogTrackID,
                        isPlaying: state.isTransportPlaying,
                        onSelectTrack: { state.selectCatalogTrack($0) },
                        onDeleteTrack: { state.deleteFile(at: $0.url) },
                        onRefresh: { state.reloadVaultAndCatalog() }
                    )

                    Spacer(minLength: 140)
                }
                .padding(14)
            }
        }
        .safeAreaInset(edge: .bottom) {
            AuraLuxuryTransportBar(
                currentTrack: currentCatalogTrack,
                isPlaying: state.isTransportPlaying,
                currentTime: state.currentTime,
                duration: state.duration,
                binauralOffsetHz: state.binauralOffsetHz,
                isBinauralActive: state.isBinauralActive,
                onTogglePlayPause: { state.isTransportPlaying.toggle() },
                onPrevious: { state.stepTrack(delta: -1) },
                onNext: { state.stepTrack(delta: 1) },
                onSeek: { state.currentTime = $0 },
                onToggleBinaural: { state.isBinauralActive.toggle() },
                onChokeAll: { state.chokeAll() }
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
        }
        .preferredColorScheme(.dark)
    }

    private var bankModeToggle: some View {
        HStack(spacing: 8) {
            modeChip(title: "PRESET BANK", isSelected: !state.isRecordableBank) {
                state.isRecordableBank = false
                state.bankTitle = "Sirens & Novelty"
                state.loadDefaultPads()
            }
            modeChip(title: "REC / PLAY BANK", isSelected: state.isRecordableBank) {
                state.isRecordableBank = true
                state.bankTitle = "Blank Record Bank"
                state.loadDefaultPads()
            }
        }
    }

    private func modeChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(isSelected ? .white : .white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    Capsule()
                        .fill(isSelected ? AuraPalette.focalCrimson : AuraPalette.surfaceElevated)
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? AuraPalette.focalCrimson : .white.opacity(0.1), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

// === WONDERLAND AURA MAIN VAULT/DSP IMPL START ===
extension AuraPlayerScreenState {
    public var canPauseTransport: Bool {
        isTransportPlaying
    }

    public var canResumeTransport: Bool {
        !isTransportPlaying && (activeCatalogTrackID != nil || playingVaultTrackID != nil)
    }

    public var canStopTransport: Bool {
        isTransportPlaying || activeCatalogTrackID != nil || playingVaultTrackID != nil
    }

    public func stopAllPlaybackState() {
        chokeAll()
        activeCatalogTrackID = nil
    }
}
// === WONDERLAND AURA MAIN VAULT/DSP IMPL END ===
