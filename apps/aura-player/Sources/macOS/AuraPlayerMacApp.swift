import AppKit
import SwiftUI
import AuraDesign
import UniformTypeIdentifiers

enum AuraMacPalette {
    static let obsidianBase = AuraTokens.ColorToken.surfaceCanvas
    static let elevatedSurface = AuraTokens.ColorToken.surfaceElevated
    static let panelBorder = Color.white.opacity(0.08)
    static let crimsonAccent = AuraTokens.ColorToken.accentFocal
    static let textPrimary = Color.white.opacity(0.94)
    static let textSecondary = Color.white.opacity(0.66)
    static let okGreen = AuraTokens.ColorToken.statusPass
    static let warnAmber = AuraTokens.ColorToken.statusWarn
}


@MainActor
final class AuraMacWorkspaceModel: ObservableObject {
    let audioEngine = AuraAudioEngine()
    private let pad64Synth = AuraPad64Synth()
    private var midiBridge: AuraMidiBridge?
    var triggerSoundboardSlotsOnPad64: Bool = false { didSet { objectWillChange.send() } }
    var selectedURL: URL? {
        didSet { objectWillChange.send() }
    }
    var vaultURL: URL? {
        didSet { objectWillChange.send() }
    }
    var vaultTracks: [URL] = [] {
        didSet { objectWillChange.send() }
    }
    var selectedBank: SoundboardPresetBank = .sirensNovelty {
        didSet { objectWillChange.send() }
    }
    var selectedPresetID: String = "flat" {
        didSet { objectWillChange.send() }
    }
    var playbackRate: Float = 1.0 {
        didSet { objectWillChange.send() }
    }
    var isPlaying: Bool = false {
        didSet { objectWillChange.send() }
    }
    var statusMessage: String = "Idle — select an audio file or vault directory" {
        didSet { objectWillChange.send() }
    }
    var sidecarSummary: String = "No sidecar inspected" {
        didSet { objectWillChange.send() }
    }
    var sidecarValid: Bool? = nil {
        didSet { objectWillChange.send() }
    }

    private let validator = AuraSidecarV15Validator()

    func openAudioFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.audio, .wav, .mp3, .aiff]
        if panel.runModal() == .OK, let url = panel.url {
            selectTrack(url)
        }
    }

    func openVaultDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let dirURL = panel.url {
            vaultURL = dirURL
            let fm = FileManager.default
            let audioExts: Set<String> = ["wav", "mp3", "m4a", "aif", "aiff", "caf", "flac"]
            let found = (try? fm.contentsOfDirectory(
                at: dirURL,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            vaultTracks = found
                .filter { audioExts.contains($0.pathExtension.lowercased()) }
                .sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }

            if let first = vaultTracks.first {
                selectTrack(first)
                statusMessage = "Vault loaded (\(vaultTracks.count) tracks): \(dirURL.lastPathComponent)"
            } else {
                statusMessage = "Vault opened (\(dirURL.lastPathComponent)) — no audio files found"
            }
        }
    }

    func selectTrack(_ url: URL) {
        selectedURL = url
        statusMessage = "Selected: \(url.lastPathComponent)"
        inspectSidecar(for: url)
    }

    func togglePlayback() {
        if isPlaying {
            audioEngine.stop()
            isPlaying = false
            statusMessage = "Stopped: \(selectedURL?.lastPathComponent ?? "Track")"
            return
        }
        guard let url = selectedURL else {
            statusMessage = "Select an audio file first"
            return
        }
        do {
            try audioEngine.play(fileURL: url)
            isPlaying = true
            statusMessage = "Playing: \(url.lastPathComponent)"
        } catch {
            isPlaying = false
            statusMessage = "Playback failed: \(error.localizedDescription)"
        }
    }

    func selectBank(_ bank: SoundboardPresetBank) {
        selectedBank = bank
        audioEngine.selectPadBank(bank)
        statusMessage = "Bank: \(bank.rawValue)"
    }

    func selectEQPreset(_ preset: EQPreset) {
        selectedPresetID = preset.id
        audioEngine.applyPreset(preset)
        statusMessage = "DSP EQ: \(preset.name) (preamp \(preset.preampDB) dB)"
    }

    func setRate(_ rate: Float) {
        playbackRate = rate
        audioEngine.playbackRate = rate
        statusMessage = String(format: "Rate: %.2fx", rate)
    }

    func padTitle(for id: Int, bank: SoundboardPresetBank) -> String {
        let clamped = max(0, min(15, id))
        let setIndex = clamped < 8 ? 0 : 1
        let padsInSet = audioEngine.dspController.pads(forSet: setIndex)
        if let match = padsInSet.first(where: { $0.id == clamped }), !match.title.isEmpty {
            return match.title
        }
        let slot = clamped < 8 ? "A\(clamped + 1)" : "B\(clamped - 7)"
        return "\(bank.rawValue) \(slot)"
    }

    func triggerPad(_ id: Int) {
        audioEngine.triggerPad(id: id)
        let title = padTitle(for: id, bank: selectedBank)
        statusMessage = "Pad #\(id + 1) (\(title)) triggered on \(selectedBank.rawValue)"
    }

    func bindMIDIIfNeeded() {
        guard midiBridge == nil else { return }
        midiBridge = AuraMidiBridge(
            onNoteOn: { [weak self] note, vel in
                Task { @MainActor in
                    self?.triggerPad64NoteOn(midiNote: note, velocity: vel)
                }
            },
            onNoteOff: { [weak self] note in
                Task { @MainActor in
                    self?.triggerPad64NoteOff(midiNote: note)
                }
            }
        )
    }

    func triggerPad64NoteOn(midiNote: UInt8, velocity: Float) {
        pad64Synth.noteOn(midiNote: midiNote, velocity: velocity)
        let slot = Int(midiNote) % 16
        if triggerSoundboardSlotsOnPad64 {
            audioEngine.triggerPad(id: slot)
        }
        let title = padTitle(for: slot, bank: selectedBank)
        statusMessage = String(
            format: "Pad 64 MIDI %d -> Slot %02d (%@) vel %.2f",
            midiNote,
            slot + 1,
            title,
            velocity
        )
    }

    func triggerPad64NoteOff(midiNote: UInt8) {
        pad64Synth.noteOff(midiNote: midiNote)
        let slot = Int(midiNote) % 16
        if triggerSoundboardSlotsOnPad64 {
            audioEngine.clearPad(id: slot)
        }
    }

    func inspectSidecar(for audioURL: URL) {
        let sidecarURL = audioURL.deletingPathExtension().appendingPathExtension("json")
        guard FileManager.default.fileExists(atPath: sidecarURL.path) else {
            sidecarValid = nil
            sidecarSummary = "No adjacent sidecar JSON at \(sidecarURL.lastPathComponent)"
            return
        }
        do {
            let verified = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
            let lufsText = verified.sidecar.measured?.inputILufs.map { String(format: "%.1f LUFS", $0) } ?? "n/a"
            let modeText = verified.sidecar.dsp?.auraRuntimeOutputMode ?? "default"
            sidecarValid = true
            sidecarSummary = "v\(verified.sidecar.schemaVersion) · \(lufsText) · mode=\(modeText) · sha256=\(verified.computedSHA256.prefix(12))…"
        } catch {
            sidecarValid = false
            sidecarSummary = "Validation error: \(error.localizedDescription)"
        }
    }
}

@main
struct AuraPlayerMacApp: App {
    @StateObject private var model = AuraMacWorkspaceModel()

    var body: some Scene {
        WindowGroup("AuraPlayer") {
            AuraMacContentView(model: model)
                .frame(minWidth: 960, minHeight: 640)
                .background(AuraMacPalette.obsidianBase)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Open Audio File...") {
                    model.openAudioFile()
                }
                .keyboardShortcut("o", modifiers: .command)

                Button("Open Vault Directory...") {
                    model.openVaultDirectory()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }
        }
    }
}

private struct AuraMacContentView: View {
    @ObservedObject var model: AuraMacWorkspaceModel

    private let padColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    @MainActor
    private func applyAuraSegmentedTint() {
        let crimsonCG = NSColor(red: 0xB0 / 255.0, green: 0x00 / 255.0, blue: 0x40 / 255.0, alpha: 1.0).cgColor
        let borderCG = NSColor(red: 0xB0 / 255.0, green: 0x00 / 255.0, blue: 0x40 / 255.0, alpha: 0.55).cgColor
        func walk(_ view: NSView) {
            if let seg = view as? NSSegmentedControl {
                seg.wantsLayer = true
                seg.layer?.cornerRadius = 6
                seg.layer?.borderWidth = 1
                seg.layer?.borderColor = borderCG
                if seg.selectedSegment >= 0 {
                    seg.layer?.backgroundColor = crimsonCG
                }
            }
            for subview in view.subviews {
                walk(subview)
            }
        }
        for window in NSApp.windows {
            if let contentView = window.contentView {
                walk(contentView)
            }
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            headerCard
            soundboardCard
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            statusBar
        }
        .padding(12)
        .frame(minWidth: 1120, idealWidth: 1280, minHeight: 780, idealHeight: 880)
        .background(AuraMacPalette.obsidianBase)
        .preferredColorScheme(.dark)
        .onAppear { try? model.audioEngine.startIfNeeded() }
        .onDisappear { model.audioEngine.stop() }
    }

    private var headerCard: some View {
        HStack(spacing: 10) {
            Button(action: {
                if model.isPlaying {
                    model.togglePlayback()
                } else if let url = model.selectedURL {
                    try? model.audioEngine.startIfNeeded()
                    model.setRate(model.playbackRate)
                    try? model.audioEngine.play(fileURL: url)
                    model.isPlaying = true
                } else {
                    model.togglePlayback()
                }
            }) {
                Label(
                    model.isPlaying ? "Pause" : "Play",
                    systemImage: model.isPlaying ? "pause.fill" : "play.fill"
                )
                .font(.system(.callout, design: .monospaced).weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(AuraMacPalette.crimsonAccent)

            Text(model.selectedURL?.lastPathComponent ?? "No Track Selected")
                .font(.system(.callout, design: .monospaced).weight(.medium))
                .foregroundStyle(AuraMacPalette.textPrimary)
                .lineLimit(1)

            Spacer()

            Button("Open File") { model.openAudioFile() }
            Button("Open Vault") { model.openVaultDirectory() }

            StatusPill(
                isActive: model.isPlaying,
                label: model.isPlaying ? "ACTIVE" : "STANDBY"
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AuraMacPalette.elevatedSurface)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var transportAndSidecarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button(action: { model.togglePlayback() }) {
                    Label(
                        model.isPlaying ? "Stop" : "Play",
                        systemImage: model.isPlaying ? "stop.fill" : "play.fill"
                    )
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(AuraMacPalette.crimsonAccent)
                .disabled(model.selectedURL == nil)

                if let url = model.selectedURL {
                    Button("Re-verify Sidecar") {
                        model.inspectSidecar(for: url)
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()
            }

            HStack(spacing: 8) {
                Image(systemName: sidecarIcon)
                    .foregroundStyle(sidecarColor)
                Text("SIDECAR V1.5:")
                    .font(.system(.caption, design: .monospaced).weight(.bold))
                    .foregroundStyle(AuraMacPalette.textSecondary)
                Text(model.sidecarSummary)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AuraMacPalette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(14)
        .background(AuraMacPalette.elevatedSurface)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var dspControlsCard: some View {
        HStack(spacing: 16) {
            Text("DSP EQ:")
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .foregroundStyle(AuraMacPalette.crimsonAccent)

            ForEach(EQPreset.builtIn) { preset in
                let active = model.selectedPresetID == preset.id
                Button(preset.name) {
                    model.selectEQPreset(preset)
                }
                .buttonStyle(.borderedProminent)
                .tint(active ? AuraMacPalette.crimsonAccent : AuraMacPalette.obsidianBase)
            }

            Spacer()

            HStack(spacing: 8) {
                Text(String(format: "Rate %.2fx", model.playbackRate))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AuraMacPalette.textSecondary)
                    .fixedSize(horizontal: true, vertical: false)
                Slider(
                    value: Binding(
                        get: { model.playbackRate },
                        set: { model.setRate($0) }
                    ),
                    in: 0.5...2.0
                )
                .frame(width: 110)
            }
        }
        .padding(12)
        .background(AuraMacPalette.elevatedSurface)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var sidecarIcon: String {
        switch model.sidecarValid {
        case .some(true): return "checkmark.shield.fill"
        case .some(false): return "exclamationmark.triangle.fill"
        case .none: return "doc.text.magnifyingglass"
        }
    }

    private var sidecarColor: Color {
        switch model.sidecarValid {
        case .some(true): return AuraMacPalette.okGreen
        case .some(false): return AuraMacPalette.crimsonAccent
        case .none: return AuraMacPalette.warnAmber
        }
    }

    private var vaultTrackListCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("VAULT TRACKS (\(model.vaultTracks.count))")
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .foregroundStyle(AuraMacPalette.crimsonAccent)

            if model.vaultTracks.isEmpty {
                Text("Open a vault directory to browse audio files.")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AuraMacPalette.textSecondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(model.vaultTracks, id: \.self) { trackURL in
                    let isSelected = model.selectedURL == trackURL
                    Button(action: { model.selectTrack(trackURL) }) {
                        HStack {
                            Text(trackURL.lastPathComponent)
                                .font(.system(.caption, design: .monospaced))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(isSelected ? AuraMacPalette.crimsonAccent.opacity(0.28) : AuraMacPalette.obsidianBase)
                        .foregroundStyle(isSelected ? Color.white : AuraMacPalette.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(AuraMacPalette.elevatedSurface)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var soundboardCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("64-PAD PRODUCTION")
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(AuraMacPalette.crimsonAccent)
                Spacer()
            }

            AuraPad64View(
                onNoteOn: { note, vel in
                    model.triggerPad64NoteOn(midiNote: note, velocity: Float(vel) / 127.0)
                },
                onNoteOff: { note in
                    model.triggerPad64NoteOff(midiNote: note)
                }
            )
        }
    }

    private var statusBar: some View {
        Text(model.statusMessage)
            .font(.system(.callout, design: .monospaced))
            .foregroundStyle(AuraMacPalette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }
}

private struct StatusPill: View {
    let isActive: Bool
    let label: String

    var body: some View {
        Text(label)
            .font(.system(.caption2, design: .monospaced).weight(.bold))
            .foregroundStyle(isActive ? Color.white : AuraMacPalette.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(isActive ? AuraMacPalette.crimsonAccent : AuraMacPalette.obsidianBase)
            .clipShape(Capsule())
    }
}
