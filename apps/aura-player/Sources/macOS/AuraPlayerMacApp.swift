import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum AuraMacPalette {
    static let obsidianBase = Color(red: 0.020, green: 0.027, blue: 0.041) // #05070A
    static let elevatedSurface = Color(red: 0.055, green: 0.071, blue: 0.102)
    static let panelBorder = Color.white.opacity(0.08)
    static let crimsonAccent = Color(red: 0.690, green: 0.000, blue: 0.251) // #B00040
    static let textPrimary = Color.white.opacity(0.94)
    static let textSecondary = Color.white.opacity(0.66)
    static let okGreen = Color(red: 0.16, green: 0.72, blue: 0.45)
    static let warnAmber = Color(red: 0.90, green: 0.62, blue: 0.14)
}

@MainActor
final class AuraMacWorkspaceModel: ObservableObject {
    let audioEngine = AuraAudioEngine()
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
                .frame(minWidth: 900, minHeight: 620)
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerCard
                transportAndSidecarCard
                dspControlsCard
                HStack(alignment: .top, spacing: 16) {
                    vaultTrackListCard
                        .frame(maxWidth: 290)
                    soundboardCard
                }
                statusBar
            }
            .padding(22)
        }
        .background(AuraMacPalette.obsidianBase)
    }

    private var headerCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("AURAPLAYER // MACOS")
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(AuraMacPalette.crimsonAccent)
                Text(model.selectedURL?.lastPathComponent ?? "No Track Selected")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AuraMacPalette.textPrimary)
            }
            Spacer()
            HStack(spacing: 10) {
                Button("Open File") { model.openAudioFile() }
                    .buttonStyle(.bordered)
                Button("Open Vault") { model.openVaultDirectory() }
                    .buttonStyle(.bordered)
                StatusPill(
                    isActive: model.isPlaying,
                    label: model.isPlaying ? "ACTIVE" : "STANDBY"
                )
            }
        }
        .padding(16)
        .background(AuraMacPalette.elevatedSurface)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AuraMacPalette.textSecondary)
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
            HStack {
                Text("SOUNDBOARD PADS")
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(AuraMacPalette.crimsonAccent)
                Spacer()
                Picker("Bank", selection: Binding(
                    get: { model.selectedBank },
                    set: { model.selectBank($0) }
                )) {
                    ForEach(SoundboardPresetBank.allCases) { bank in
                        Text(bank.rawValue).tag(bank)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 230)
            }

            LazyVGrid(columns: padColumns, spacing: 8) {
                ForEach(0..<16, id: \.self) { padID in
                    Button(action: { model.triggerPad(padID) }) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(String(format: "%02d", padID + 1))
                                .font(.system(.caption2, design: .monospaced).weight(.bold))
                                .foregroundStyle(AuraMacPalette.crimsonAccent)
                            Text(model.padTitle(for: padID, bank: model.selectedBank))
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(AuraMacPalette.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(AuraMacPalette.obsidianBase)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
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

private struct SoundboardPadCell: View {
    let padID: Int
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(String(format: "%02d", padID + 1))
                    .font(.system(.caption2, design: .monospaced).weight(.bold))
                    .foregroundStyle(AuraMacPalette.crimsonAccent)
                Text(title)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AuraMacPalette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(AuraMacPalette.obsidianBase)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(AuraMacPalette.panelBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
