import SwiftUI

public struct AuraRoundPadModel: Identifiable, Equatable {
    public let id: Int
    public var title: String
    public var subtitle: String
    public var isPlaying: Bool
    public var isRecording: Bool
    public var hasAudio: Bool

    public init(
        id: Int,
        title: String,
        subtitle: String = "",
        isPlaying: Bool = false,
        isRecording: Bool = false,
        hasAudio: Bool = false
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.isPlaying = isPlaying
        self.isRecording = isRecording
        self.hasAudio = hasAudio
    }
}

public enum AuraPalette {
    public static let obsidianBase = Color(red: 0x05 / 255.0, green: 0x07 / 255.0, blue: 0x0A / 255.0)
    public static let surfaceElevated = Color(red: 0x0B / 255.0, green: 0x0F / 255.0, blue: 0x16 / 255.0)
    public static let focalCrimson = Color(red: 0xB0 / 255.0, green: 0x00 / 255.0, blue: 0x40 / 255.0)
    public static let neonCyan = Color(red: 0x00 / 255.0, green: 0xF0 / 255.0, blue: 0xFF / 255.0)
    public static let violetPulse = Color(red: 0xAA / 255.0, green: 0x00 / 255.0, blue: 0xFF / 255.0)
    public static let emeraldActive = Color(red: 0x00 / 255.0, green: 0xFF / 255.0, blue: 0x66 / 255.0)
}

public struct AuraRoundPadView: View {
    public let pad: AuraRoundPadModel
    public let showsRecordAndPlayControls: Bool
    public let onRecordTap: () -> Void
    public let onPlayTap: () -> Void
    public let onCenterTap: () -> Void

    public init(
        pad: AuraRoundPadModel,
        showsRecordAndPlayControls: Bool = true,
        onRecordTap: @escaping () -> Void,
        onPlayTap: @escaping () -> Void,
        onCenterTap: @escaping () -> Void
    ) {
        self.pad = pad
        self.showsRecordAndPlayControls = showsRecordAndPlayControls
        self.onRecordTap = onRecordTap
        self.onPlayTap = onPlayTap
        self.onCenterTap = onCenterTap
    }

    private var ringColor: Color {
        if pad.isRecording { return AuraPalette.focalCrimson }
        if pad.isPlaying { return AuraPalette.emeraldActive }
        if pad.hasAudio { return AuraPalette.neonCyan }
        return AuraPalette.violetPulse.opacity(0.65)
    }

    public var body: some View {
        VStack(spacing: 6) {
            if showsRecordAndPlayControls {
                upperRecordButton
            }
            centerDisc
            if showsRecordAndPlayControls {
                lowerPlayButton
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AuraPalette.obsidianBase.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(ringColor.opacity(0.28), lineWidth: 1)
                )
        )
    }

    private var upperRecordButton: some View {
        Button(action: onRecordTap) {
            HStack(spacing: 4) {
                Circle()
                    .fill(pad.isRecording ? Color.white : AuraPalette.focalCrimson)
                    .frame(width: 6, height: 6)
                Text(pad.isRecording ? "STOP" : "REC")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.8)
            }
            .foregroundStyle(pad.isRecording ? Color.white : AuraPalette.focalCrimson)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(pad.isRecording ? AuraPalette.focalCrimson : AuraPalette.surfaceElevated)
                    .overlay(
                        Capsule()
                            .stroke(AuraPalette.focalCrimson.opacity(0.85), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var centerDisc: some View {
        Button(action: onCenterTap) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [AuraPalette.surfaceElevated, AuraPalette.obsidianBase],
                            center: .center,
                            startRadius: 4,
                            endRadius: 44
                        )
                    )
                    .frame(width: 76, height: 76)

                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [ringColor, AuraPalette.violetPulse, AuraPalette.neonCyan, ringColor],
                            center: .center
                        ),
                        lineWidth: pad.isPlaying || pad.isRecording ? 3 : 2
                    )
                    .frame(width: 76, height: 76)
                    .shadow(color: ringColor.opacity(pad.isPlaying || pad.isRecording ? 0.65 : 0.25), radius: 8)

                VStack(spacing: 2) {
                    Text(String(format: "%02d", pad.id + 1))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AuraPalette.neonCyan)

                    Text(pad.title)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    if !pad.subtitle.isEmpty {
                        Text(pad.subtitle)
                            .font(.system(size: 8, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 6)
            }
        }
        .buttonStyle(.plain)
    }

    private var lowerPlayButton: some View {
        Button(action: onPlayTap) {
            HStack(spacing: 4) {
                Image(systemName: pad.isPlaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 9, weight: .bold))
                Text(pad.isPlaying ? "PLAYING" : "PLAY")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.8)
            }
            .foregroundStyle(
                pad.hasAudio || pad.isPlaying
                    ? (pad.isPlaying ? AuraPalette.obsidianBase : AuraPalette.emeraldActive)
                    : .white.opacity(0.35)
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(pad.isPlaying ? AuraPalette.emeraldActive : AuraPalette.surfaceElevated)
                    .overlay(
                        Capsule()
                            .stroke(
                                pad.isPlaying
                                    ? AuraPalette.emeraldActive
                                    : (pad.hasAudio ? AuraPalette.emeraldActive.opacity(0.75) : .white.opacity(0.15)),
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!pad.hasAudio && !pad.isPlaying)
    }
}

public struct AuraRoundPadGridView: View {
    public let pads: [AuraRoundPadModel]
    public let showsRecordAndPlayControls: Bool
    public let onRecordTap: (Int) -> Void
    public let onPlayTap: (Int) -> Void
    public let onCenterTap: (Int) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    public init(
        pads: [AuraRoundPadModel],
        showsRecordAndPlayControls: Bool = true,
        onRecordTap: @escaping (Int) -> Void,
        onPlayTap: @escaping (Int) -> Void,
        onCenterTap: @escaping (Int) -> Void
    ) {
        self.pads = pads
        self.showsRecordAndPlayControls = showsRecordAndPlayControls
        self.onRecordTap = onRecordTap
        self.onPlayTap = onPlayTap
        self.onCenterTap = onCenterTap
    }

    public var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(pads) { pad in
                AuraRoundPadView(
                    pad: pad,
                    showsRecordAndPlayControls: showsRecordAndPlayControls,
                    onRecordTap: { onRecordTap(pad.id) },
                    onPlayTap: { onPlayTap(pad.id) },
                    onCenterTap: { onCenterTap(pad.id) }
                )
            }
        }
        .padding(12)
        .background(AuraPalette.obsidianBase)
    }
}
