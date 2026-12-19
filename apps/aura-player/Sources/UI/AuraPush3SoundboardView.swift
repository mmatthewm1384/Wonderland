import SwiftUI

struct Push3PadSpec: Identifiable {
    let id: Int
    let title: String
    let accent: Color
    var level: Double
}

struct AuraPush3SoundboardView: View {
    @StateObject private var audio = AuraPadAudioController()
    @State private var selectedBank = "Pop / EDM / Emo-Punk (Am/C)"
    @State private var crossfeed: Double = 0.25
    @State private var activePads: Set<Int> = []
    @State private var isPlaying = true

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    private let pads: [Push3PadSpec] = [
        .init(id: 0,  title: "KICK",       accent: Color(hex: 0x00F0FF), level: 0.78),
        .init(id: 1,  title: "SNARE",      accent: Color(hex: 0xB00040), level: 0.65),
        .init(id: 2,  title: "CLAP",       accent: Color(hex: 0xFFB84D), level: 0.72),
        .init(id: 3,  title: "RIM",        accent: Color(hex: 0xAA00FF), level: 0.48),
        .init(id: 4,  title: "CLOSED HAT", accent: Color(hex: 0x00FF66), level: 0.52),
        .init(id: 5,  title: "OPEN HAT",   accent: Color(hex: 0x00FF66), level: 0.60),
        .init(id: 6,  title: "CRASH",      accent: Color(hex: 0x00F0FF), level: 0.80),
        .init(id: 7,  title: "RISER",      accent: Color(hex: 0xFF3366), level: 0.70),
        .init(id: 8,  title: "SUB A1",     accent: Color(hex: 0xFFB84D), level: 0.85),
        .init(id: 9,  title: "REESE C2",   accent: Color(hex: 0xAA00FF), level: 0.68),
        .init(id: 10, title: "AM CHORD",   accent: Color(hex: 0x00F0FF), level: 0.74),
        .init(id: 11, title: "FMAJ7",      accent: Color(hex: 0xB00040), level: 0.66),
        .init(id: 12, title: "G6 CHORD",   accent: Color(hex: 0xFFB84D), level: 0.70),
        .init(id: 13, title: "C CHORD",    accent: Color(hex: 0xFFB84D), level: 0.75),
        .init(id: 14, title: "LEAD E5",    accent: Color(hex: 0x00FF66), level: 0.62),
        .init(id: 15, title: "DOWN",       accent: Color(hex: 0xAA00FF), level: 0.55),
    ]

    var body: some View {
        ZStack {
            Color(hex: 0x05070A).ignoresSafeArea()

            VStack(spacing: 14) {
                headerBar
                bankRow
                padGrid
                dspSliders
                transportRow
                statusFooter
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .preferredColorScheme(.dark)
    }

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("AURA PLAYER")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(.white)
                HStack(spacing: 6) {
                    Circle()
                        .fill(audio.isEngineRunning ? Color(hex: 0x00FF66) : .orange)
                        .frame(width: 6, height: 6)
                    Text("Main Mixer • 44.1 kHz")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: "waveform")
                    .foregroundStyle(Color(hex: 0xFFB84D))
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(.white.opacity(0.8))
                Image(systemName: "headphones")
                    .foregroundStyle(.white.opacity(0.8))
            }
            .font(.subheadline)
        }
    }

    private var bankRow: some View {
        Menu {
            Button("Pop / EDM / Emo-Punk (Am/C)") { selectedBank = "Pop / EDM / Emo-Punk (Am/C)" }
            Button("Sirens & Novelty") { selectedBank = "Sirens & Novelty" }
        } label: {
            HStack {
                Text(selectedBank)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(Color(hex: 0x11151C))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.12), lineWidth: 1))
        }
    }

    private var padGrid: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(pads, id: \.id) { pad in
                Push3PadCell(pad: pad, isActive: activePads.contains(pad.id)) {
                    let padId = pad.id
                    let controller = audio
                    activePads.insert(padId)
                    controller.triggerProductionPad(padId)
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 160_000_000)
                        activePads.remove(padId)
                    }
                }
            }
        }
    }

    private var dspSliders: some View {
        HStack(spacing: 12) {
            sliderColumn("BINAURAL CROSSFEED", value: $crossfeed)
            sliderColumn(
                "MASTER VOL",
                value: Binding(
                    get: { Double(audio.masterVolume) },
                    set: { audio.masterVolume = Float($0) }
                )
            )
            sliderColumn("FILTER / DSP", value: $audio.filterNormalized)
        }
        .padding(.top, 4)
    }

    private func sliderColumn(_ label: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
            Slider(value: value, in: 0...1)
                .tint(.white.opacity(0.85))
        }
    }

    private var transportRow: some View {
        HStack(spacing: 12) {
            Button {
                isPlaying.toggle()
            } label: {
                Image(systemName: isPlaying ? "play.fill" : "pause.fill")
                    .font(.headline)
                    .foregroundStyle(Color(hex: 0x00FF66))
                    .frame(width: 44, height: 36)
                    .background(Color(hex: 0x11151C))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            Button {
                audio.stopAll()
            } label: {
                transportIcon("stop.fill")
            }
            Spacer()
            transportIcon("shuffle")
            transportIcon("backward.fill")
            transportIcon("forward.fill")
        }
    }

    private func transportIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.75))
            .frame(width: 36, height: 36)
            .background(Color(hex: 0x11151C))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var statusFooter: some View {
        Text("BANK: \(selectedBank.uppercased()) • 16 PADS ACTIVE")
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(.white.opacity(0.45))
            .padding(.top, 2)
    }
}

private struct Push3PadCell: View {
    let pad: Push3PadSpec
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(hex: 0x0E1218))

                    RadialGradient(
                        colors: [
                            pad.accent.opacity(isActive ? 0.95 : 0.45),
                            pad.accent.opacity(isActive ? 0.35 : 0.10),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: geo.size.width * 0.72
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading) {
                        Text(String(format: "%02d", pad.id + 1))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.9))

                        Spacer()

                        Text(pad.title)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)

                        GeometryReader { bar in
                            Capsule()
                                .fill(Color.white.opacity(0.18))
                                .overlay(alignment: .leading) {
                                    Capsule()
                                        .fill(pad.accent)
                                        .frame(width: bar.size.width * pad.level)
                                }
                        }
                        .frame(height: 3)
                    }
                    .padding(7)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(pad.accent.opacity(isActive ? 1.0 : 0.75), lineWidth: isActive ? 2.2 : 1.4)
                )
                .scaleEffect(isActive ? 0.96 : 1.0)
                .animation(.easeOut(duration: 0.08), value: isActive)
            }
            .aspectRatio(1, contentMode: .fit)
        }
        .buttonStyle(.plain)
    }
}

private extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
