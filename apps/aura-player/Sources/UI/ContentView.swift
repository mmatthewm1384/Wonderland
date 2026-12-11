import SwiftUI
import UniformTypeIdentifiers

private extension Color {
    static let auraPlayerSurfaceBg = Color(red: 0.02, green: 0.027, blue: 0.04)     // #05070A
    static let auraPlayerFocalRed = Color(red: 0.69, green: 0.0, blue: 0.251)        // #B00040
    static let auraPlayerVioletAccent = Color(red: 0.667, green: 0.0, blue: 1.0)      // #AA00FF
    static let auraPlayerCyanAccent = Color(red: 0.0, green: 0.941, blue: 1.0)        // #00F0FF
    static let auraPlayerEmeraldAccent = Color(red: 0.0, green: 1.0, blue: 0.4)        // #00FF66
}

public struct ContentView: View {
    @State private var audioEngine = AuraAudioEngine()
    @State private var showEQSheet = false
    @State private var showFilePicker = false
    @State private var selectedTrackName: String = "No Local File Loaded"
    @State private var vaultFiles: [URL] = []
    @State private var padToClearID: Int = 0
    @State private var statusMessage: String = "READY"

    private var dsp: AuraDSPController { audioEngine.dspController }

    public init() {}

    @State private var pendingDeletionURL: URL? = nil

public var body: some View {
        ZStack {
            Color.auraPlayerSurfaceBg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    headerBar
                    musicTrackCard
                    vaultBrowserCard
                    playbackConsoleCard
                    padClearBar
                    AuraSoundboardView(engine: audioEngine)
                        .frame(minHeight: 460)
                    statusFooter
                }
                .padding(16)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showEQSheet) {
            eqSheetView
        }
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        ) { result in
            handleImportedAudio(result)
        }
        .task {
            refreshVaultFiles()
            do {
                try audioEngine.startIfNeeded()
                statusMessage = "ENGINE READY"
            } catch {
                statusMessage = "INIT NOTICE: \(error.localizedDescription)"
            }
        }
    

        .auraVaultDeleteConfirmation(pendingDeletionURL: $pendingDeletionURL) { confirmedURL in
            handleConfirmedVaultDelete(confirmedURL)
        }
}

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("AURA PLAYER")
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundStyle(Color.auraPlayerCyanAccent)
                Text("LOCAL VAULT • 10-BAND EQ • SOUNDBOARD")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                showEQSheet = true
            } label: {
                Label("10-Band EQ", systemImage: "slider.vertical.3")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.auraPlayerVioletAccent.opacity(0.2))
                    .foregroundStyle(Color.auraPlayerVioletAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.auraPlayerVioletAccent.opacity(0.6), lineWidth: 1)
                    )
            }
        }
    }

    private var musicTrackCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("LOCAL AUDIO FILE")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.auraPlayerCyanAccent)
                Spacer()
                Button("Load File") {
                    showFilePicker = true
                }
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.auraPlayerCyanAccent)
            }

            Text(selectedTrackName)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1)

            HStack(spacing: 12) {
                Button("Pause") {
                    audioEngine.pause()
                    statusMessage = "PAUSED"
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)

                Button("Resume") {
                    do {
                        try audioEngine.resume()
                        statusMessage = "PLAYING"
                    } catch {
                        statusMessage = "RESUME ERR: \(error.localizedDescription)"
                    }
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.auraPlayerEmeraldAccent)

                Button("Stop") {
                    audioEngine.stop()
                    statusMessage = "STOPPED"
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.auraPlayerFocalRed)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var vaultBrowserCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("AURAVAULT TRACKS (\(vaultFiles.count))")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.auraPlayerVioletAccent)
                Spacer()
                Button("Refresh") {
                    refreshVaultFiles()
                    statusMessage = "VAULT SCANNED (\(vaultFiles.count))"
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.auraPlayerCyanAccent)
            }

            if vaultFiles.isEmpty {
                Text("No local audio files in AuraVault yet. Tap Load File or record a pad.")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vaultFiles, id: \.path) { url in
                    Button {
                        playLocalAudio(url: url)
                    } label: {
                        HStack {
                            Image(systemName: "waveform")
                                .foregroundStyle(Color.auraPlayerCyanAccent)
                            Text(url.lastPathComponent)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Text("PLAY")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color.auraPlayerEmeraldAccent)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var playbackConsoleCard: some View {
        let rateBinding = Binding<Float>(
            get: { dsp.playbackRate },
            set: { dsp.playbackRate = $0 }
        )
        let pitchBinding = Binding<Float>(
            get: { dsp.pitchCents },
            set: { dsp.pitchCents = $0 }
        )
        let offsetBinding = Binding<Double>(
            get: { dsp.audioDelayMs },
            set: { dsp.audioDelayMs = $0 }
        )

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("DSP RATE, PITCH & OFFSET")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.auraPlayerEmeraldAccent)
                Spacer()
                Button("Reset") {
                    dsp.playbackRate = 1.0
                    dsp.pitchCents = 0.0
                    dsp.audioDelayMs = 0.0
                    statusMessage = "RESET 1.0x"
                }
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.auraPlayerCyanAccent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Rate: \(String(format: "%.2fx", dsp.playbackRate))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white)
                Slider(value: rateBinding, in: 0.25...4.0)
                    .tint(.auraPlayerCyanAccent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Pitch: \(Int(dsp.pitchCents)) cents")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white)
                Slider(value: pitchBinding, in: -2400...2400, step: 50)
                    .tint(.auraPlayerVioletAccent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Audio Offset: \(Int(dsp.audioDelayMs)) ms")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white)
                Slider(value: offsetBinding, in: -5000...5000, step: 50)
                    .tint(.auraPlayerFocalRed)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var padClearBar: some View {
        let padPickerBinding = Binding<Int>(
            get: { padToClearID },
            set: { padToClearID = $0 }
        )

        return HStack(spacing: 10) {
            Text("PAD CLEAR:")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)

            Picker("Pad", selection: padPickerBinding) {
                ForEach(0..<AuraDSPController.totalPads, id: \.self) { idx in
                    let label = idx < 8 ? "A\(idx + 1)" : "B\(idx - 7)"
                    Text(label).tag(idx)
                }
            }
            .pickerStyle(.menu)
            .tint(Color.auraPlayerCyanAccent)

            Spacer()

            Button("Clear Pad") {
                audioEngine.clearPad(id: padToClearID)
                refreshVaultFiles()
                let label = padToClearID < 8 ? "A\(padToClearID + 1)" : "B\(padToClearID - 7)"
                statusMessage = "CLEARED PAD \(label)"
            }
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.auraPlayerFocalRed.opacity(0.2))
            .foregroundStyle(Color.auraPlayerFocalRed)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(10)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var statusFooter: some View {
        Text(statusMessage)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var eqSheetView: some View {
        NavigationStack {
            ZStack {
                Color.auraPlayerSurfaceBg.ignoresSafeArea()
                VStack(spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(EQPreset.builtIn) { preset in
                                let active = dsp.activePresetID == preset.id
                                Button(preset.name) {
                                    dsp.applyPreset(preset)
                                }
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(active ? Color.auraPlayerVioletAccent : Color.white.opacity(0.08))
                                .foregroundStyle(active ? .white : .secondary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(.horizontal)
                    }

                    HStack(alignment: .bottom, spacing: 6) {
                        ForEach(EQPreset.frequencies.indices, id: \.self) { idx in
                            let freq = EQPreset.frequencies[idx]
                            let label = freq >= 1000 ? "\(Int(freq / 1000))k" : "\(Int(freq))"
                            VStack(spacing: 6) {
                                Text(String(format: "%.0f", dsp.bandGains[idx]))
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                Slider(
                                    value: Binding(
                                        get: { dsp.bandGains[idx] },
                                        set: { dsp.setBandGain(index: idx, gainDB: $0) }
                                    ),
                                    in: -12...12
                                )
                                .tint(.auraPlayerCyanAccent)
                                Text(label)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("10-Band Parametric EQ")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showEQSheet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func refreshVaultFiles() {
        vaultFiles = audioEngine.vaultAudioFiles()
    }

    private func playLocalAudio(url: URL) {
        do {
            try audioEngine.play(fileURL: url)
            selectedTrackName = url.lastPathComponent
            statusMessage = "PLAYING \(url.lastPathComponent)"
        } catch {
            statusMessage = "PLAY ERR: \(error.localizedDescription)"
        }
    }

    private func handleImportedAudio(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let gainedAccess = url.startAccessingSecurityScopedResource()
            defer {
                if gainedAccess { url.stopAccessingSecurityScopedResource() }
            }
            playLocalAudio(url: url)
            refreshVaultFiles()
        case .failure(let error):
            statusMessage = "PICKER ERR: \(error.localizedDescription)"
        }
    }

    @MainActor
    private func handleConfirmedVaultDelete(_ targetURL: URL) {
        let manager = AudioVaultManager()
        _ = try? manager.deleteVaultTrack(
            at: targetURL,
            activePlayingURL: nil,
            stopPlayback: {}
        )
    }
}

import SwiftUI

struct AuraVaultRowSwipeModifier: ViewModifier {
    let fileURL: URL
    let onDelete: (URL) -> Void

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) {
                    onDelete(fileURL)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .tint(Color(red: 0.690, green: 0.000, blue: 0.251)) // #B00040
            }
    }
}

extension View {
    func auraVaultSwipeDelete(fileURL: URL, onDelete: @escaping (URL) -> Void) -> some View {
        modifier(AuraVaultRowSwipeModifier(fileURL: fileURL, onDelete: onDelete))
    }
}

struct AuraVaultDeleteConfirmationModifier: ViewModifier {
    @Binding var pendingDeletionURL: URL?
    let onConfirmDelete: (URL) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "Delete Vault File?",
            isPresented: Binding(
                get: { pendingDeletionURL != nil },
                set: { if !$0 { pendingDeletionURL = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDeletionURL
        ) { targetURL in
            Button("Delete \(targetURL.lastPathComponent)", role: .destructive) {
                let urlToDelete = targetURL
                pendingDeletionURL = nil
                onConfirmDelete(urlToDelete)
            }
            Button("Cancel", role: .cancel) {
                pendingDeletionURL = nil
            }
        } message: { targetURL in
            Text("Permanently remove \(targetURL.lastPathComponent) and any adjacent sidecar file from AuraVault?")
        }
    }
}

extension View {
    func auraVaultDeleteConfirmation(
        pendingDeletionURL: Binding<URL?>,
        onConfirmDelete: @escaping (URL) -> Void
    ) -> some View {
        modifier(
            AuraVaultDeleteConfirmationModifier(
                pendingDeletionURL: pendingDeletionURL,
                onConfirmDelete: onConfirmDelete
            )
        )
    }
}

// --- WONDERLAND AURA MAIN VAULT/DSP OPTION B START ---
// Wire these helpers inside ContentView.swift once @State properties are connected:
// - Disable Pause when !isLocalPlaying; disable Resume when !(hasLoadedFile && !isLocalPlaying);
//   disable Stop when !(hasLoadedFile || isLocalPlaying).
// - Render AuraVaultDSPHelpers.displayTrackTitle(for: url) + url.lastPathComponent,
//   toggling row badge between PLAY and STOP when playing.
// - Show ACTIVE badge when Rate != 1.0, Pitch != 0, or Audio Offset != 0, and reset all 3 on Reset.
// - Require 2-step confirmation on Clear Pad with #B00040 crimson border/fill contrast.
// --- WONDERLAND AURA MAIN VAULT/DSP OPTION B END ---

// === WONDERLAND AURA MAIN VAULT/DSP IMPL START ===
// Reusable AURA obsidian (#05070A) & crimson (#B00040) components for main vault/DSP UI.
private struct AuraObsidianCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(Color(red: 0.02, green: 0.027, blue: 0.04))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    fileprivate func auraObsidianCard() -> some View {
        modifier(AuraObsidianCardStyle())
    }
}
// === WONDERLAND AURA MAIN VAULT/DSP IMPL END ===

// === WONDERLAND CONTENTVIEW VAULT/DSP WIRING START ===
import SwiftUI

struct AuraVaultDSPStatusStrip: View {
    let playbackRate: Float
    let pitchCents: Float
    let delayMs: Double
    let canPause: Bool
    let canResume: Bool
    let canStop: Bool
    let onPause: () -> Void
    let onResume: () -> Void
    let onStopAll: () -> Void

    private var dspModified: Bool {
        AuraVaultDSPViewModel.isDSPModified(
            rate: playbackRate,
            pitchCents: pitchCents,
            delayMs: delayMs
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DSP & TRANSPORT")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
                if dspModified {
                    Text("ACTIVE")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AuraPalette.focalCrimson.opacity(0.22))
                        .foregroundStyle(AuraPalette.focalCrimson)
                        .clipShape(Capsule())
                }
            }

            HStack(spacing: 12) {
                Text("Rate: \(AuraVaultDSPViewModel.rateText(playbackRate))")
                Text("Pitch: \(AuraVaultDSPViewModel.pitchText(pitchCents))")
                Text("Offset: \(AuraVaultDSPViewModel.offsetText(delayMs))")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.white.opacity(0.85))

            HStack(spacing: 10) {
                Button("Pause", action: onPause)
                    .buttonStyle(.bordered)
                    .disabled(!canPause)

                Button("Resume", action: onResume)
                    .buttonStyle(.bordered)
                    .disabled(!canResume)

                Button("Stop All", role: .destructive, action: onStopAll)
                    .buttonStyle(.borderedProminent)
                    .tint(AuraPalette.focalCrimson)
                    .disabled(!canStop)
            }
        }
        .auraObsidianCard()
    }
}

struct AuraVaultSlotBadgeView: View {
    let slotIndex: Int
    let fileURL: URL

    var body: some View {
        HStack(spacing: 8) {
            Text(AuraVaultDSPViewModel.padSlotCode(for: slotIndex))
                .font(.caption.weight(.bold).monospaced())
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(AuraPalette.surfaceElevated)
                .foregroundStyle(AuraPalette.neonCyan)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(AuraVaultDSPViewModel.trackDisplayTitle(for: fileURL))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(fileURL.lastPathComponent)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }
        }
    }
}
// === WONDERLAND CONTENTVIEW VAULT/DSP WIRING END ===
