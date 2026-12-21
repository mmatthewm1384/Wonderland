import SwiftUI

enum PadCategory: Sendable {
    case bass808    // #B00040 crimson
    case drums      // Wonderland cyan
    case synths     // Electric violet
    case voxFX      // Magenta

    var baseColor: Color {
        switch self {
        case .bass808: Color(red: 0xB0 / 255.0, green: 0x00 / 255.0, blue: 0x40 / 255.0)
        case .drums:   Color(red: 0x00 / 255.0, green: 0xE5 / 255.0, blue: 0xFF / 255.0)
        case .synths:  Color(red: 0x8B / 255.0, green: 0x5C / 255.0, blue: 0xF6 / 255.0)
        case .voxFX:   Color(red: 0xF4 / 255.0, green: 0x2A / 255.0, blue: 0x9C / 255.0)
        }
    }

    var glowColor: Color {
        switch self {
        case .bass808: Color(red: 0xFF / 255.0, green: 0x2A / 255.0, blue: 0x6D / 255.0)
        case .drums:   Color(red: 0x5C / 255.0, green: 0xF5 / 255.0, blue: 0xFF / 255.0)
        case .synths:  Color(red: 0xC4 / 255.0, green: 0x99 / 255.0, blue: 0xFF / 255.0)
        case .voxFX:   Color(red: 0xFF / 255.0, green: 0x7A / 255.0, blue: 0xC6 / 255.0)
        }
    }
}

struct ProductionPadSpec: Identifiable, Sendable {
    let id: Int
    let label: String
    let category: PadCategory
    let midiNote: UInt8
}

struct AuraPad64View: View {
    let onNoteOn: (UInt8, UInt8) -> Void
    let onNoteOff: (UInt8) -> Void

    @State private var activePads: Set<Int> = []
    @State private var selectedScale = "Pentatonic"
    private let scales = ["Minor", "Major", "Pentatonic"]
    private let spacing: CGFloat = 5

    private static let pads: [ProductionPadSpec] = [
        .init(id: 1,  label: "808 Sub",     category: .bass808, midiNote: 36),
        .init(id: 2,  label: "Kick Trap",   category: .drums,   midiNote: 37),
        .init(id: 3,  label: "Snare Rim",   category: .drums,   midiNote: 38),
        .init(id: 4,  label: "Hat Crisp",   category: .drums,   midiNote: 39),
        .init(id: 5,  label: "Chord Stab",  category: .synths,  midiNote: 40),
        .init(id: 6,  label: "Arp Pluck",   category: .synths,  midiNote: 41),
        .init(id: 7,  label: "Bass Growl",  category: .bass808, midiNote: 42),
        .init(id: 8,  label: "Vox Chop",    category: .voxFX,   midiNote: 43),
        .init(id: 9,  label: "Rim Shot",    category: .drums,   midiNote: 44),
        .init(id: 10, label: "Shaker",      category: .drums,   midiNote: 45),
        .init(id: 11, label: "Lead Saw",    category: .synths,  midiNote: 46),
        .init(id: 12, label: "Pad Swell",   category: .synths,  midiNote: 47),
        .init(id: 13, label: "Rise FX",     category: .voxFX,   midiNote: 48),
        .init(id: 14, label: "Impact",      category: .voxFX,   midiNote: 49),
        .init(id: 15, label: "Sub Glide",   category: .bass808, midiNote: 50),
        .init(id: 16, label: "Crash Tail",  category: .voxFX,   midiNote: 51),
        .init(id: 17, label: "808 Boom",    category: .bass808, midiNote: 52),
        .init(id: 18, label: "Kick Punch",  category: .drums,   midiNote: 53),
        .init(id: 19, label: "Snare Clap",  category: .drums,   midiNote: 54),
        .init(id: 20, label: "Hat Closed",  category: .drums,   midiNote: 55),
        .init(id: 21, label: "Hat Open",    category: .drums,   midiNote: 56),
        .init(id: 22, label: "Perc Rim",    category: .drums,   midiNote: 57),
        .init(id: 23, label: "Sub Drop",    category: .bass808, midiNote: 58),
        .init(id: 24, label: "Synth Pluck", category: .synths,  midiNote: 59),
        .init(id: 25, label: "Organ Stab",  category: .synths,  midiNote: 60),
        .init(id: 26, label: "Brass Hit",   category: .synths,  midiNote: 61),
        .init(id: 27, label: "Vox Echo",    category: .voxFX,   midiNote: 62),
        .init(id: 28, label: "Lead Square", category: .synths,  midiNote: 63),
        .init(id: 29, label: "Pad Ambient", category: .synths,  midiNote: 64),
        .init(id: 30, label: "Noise Sweep", category: .voxFX,   midiNote: 65),
        .init(id: 31, label: "Laser FX",    category: .voxFX,   midiNote: 66),
        .init(id: 32, label: "Tom High",    category: .drums,   midiNote: 67),
        .init(id: 33, label: "Tom Low",     category: .drums,   midiNote: 68),
        .init(id: 34, label: "Ride Cymbal", category: .drums,   midiNote: 69),
        .init(id: 35, label: "Cowbell",     category: .drums,   midiNote: 70),
        .init(id: 36, label: "Clave",       category: .drums,   midiNote: 71),
        .init(id: 37, label: "Rim Click",   category: .drums,   midiNote: 72),
        .init(id: 38, label: "Bass Fuzz",   category: .bass808, midiNote: 73),
        .init(id: 39, label: "Sub Deep",    category: .bass808, midiNote: 74),
        .init(id: 40, label: "Chord Pad",   category: .synths,  midiNote: 75),
        .init(id: 41, label: "Synth Bell",  category: .synths,  midiNote: 76),
        .init(id: 42, label: "Flute FX",    category: .voxFX,   midiNote: 77),
        .init(id: 43, label: "Vocal Run",   category: .voxFX,   midiNote: 78),
        .init(id: 44, label: "Arp Wave",    category: .synths,  midiNote: 79),
        .init(id: 45, label: "Bass Reese",  category: .bass808, midiNote: 80),
        .init(id: 46, label: "Sub 808",     category: .bass808, midiNote: 81),
        .init(id: 47, label: "Kick Heavy",  category: .drums,   midiNote: 82),
        .init(id: 48, label: "Snare Tight", category: .drums,   midiNote: 83),
        .init(id: 49, label: "Hat Roll",    category: .drums,   midiNote: 84),
        .init(id: 50, label: "Perc Bongo",  category: .drums,   midiNote: 85),
        .init(id: 51, label: "Crash Bell",  category: .drums,   midiNote: 86),
        .init(id: 52, label: "Reverse FX",  category: .voxFX,   midiNote: 87),
        .init(id: 53, label: "Chord Jazz",  category: .synths,  midiNote: 88),
        .init(id: 54, label: "Pad Warm",    category: .synths,  midiNote: 89),
        .init(id: 55, label: "Lead Saw 2",  category: .synths,  midiNote: 90),
        .init(id: 56, label: "Vox Hook",    category: .voxFX,   midiNote: 91),
        .init(id: 57, label: "Sub Heavy",   category: .bass808, midiNote: 92),
        .init(id: 58, label: "Bass Slap",   category: .bass808, midiNote: 93),
        .init(id: 59, label: "Kick Thump",  category: .drums,   midiNote: 94),
        .init(id: 60, label: "Snare Wood",  category: .drums,   midiNote: 95),
        .init(id: 61, label: "Hat Sizzle",  category: .drums,   midiNote: 96),
        .init(id: 62, label: "Tambourine",  category: .drums,   midiNote: 97),
        .init(id: 63, label: "Riser Short", category: .voxFX,   midiNote: 98),
        .init(id: 64, label: "Crash Ride",  category: .voxFX,   midiNote: 99),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("AURA PAD 64")
                        .font(.system(.caption, design: .monospaced).weight(.bold))
                        .foregroundStyle(PadCategory.bass808.glowColor)
                    Text("\(selectedScale.uppercased()) • ROOT C4")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.65))
                }

                Spacer(minLength: 12)

                HStack(spacing: 4) {
                    ForEach(scales, id: \.self) { scale in
                        let selected = selectedScale == scale
                        Button(scale) { selectedScale = scale }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .foregroundStyle(selected ? Color.white : Color.white.opacity(0.75))
                            .background(selected ? PadCategory.bass808.baseColor : Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                }
                .fixedSize()

                HStack(spacing: 14) {
                    metricReadout("CUTOFF", "72%")
                    metricReadout("DECAY", "34%")
                    metricReadout("REVERB", "28%")
                }
                .fixedSize()
            }

            GeometryReader { geo in
                let padWidth = max(36, floor((geo.size.width - spacing * 7) / 8))
                let padHeight = max(34, min(padWidth * 1.04, floor((geo.size.height - spacing * 7) / 8)))

                VStack(spacing: spacing) {
                    ForEach(0..<8, id: \.self) { row in
                        HStack(spacing: spacing) {
                            ForEach(0..<8, id: \.self) { col in
                                let pad = Self.pads[row * 8 + col]
                                Push3MatrixPad(
                                    pad: pad,
                                    width: padWidth,
                                    height: padHeight,
                                    isActive: activePads.contains(pad.id),
                                    onPressDown: {
                                        activePads.insert(pad.id)
                                        onNoteOn(pad.midiNote, 112)
                                    },
                                    onPressUp: {
                                        activePads.remove(pad.id)
                                        onNoteOff(pad.midiNote)
                                    }
                                )
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .frame(minHeight: 460)
            .padding(8)
            .background(Color.black.opacity(0.42))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func metricReadout(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.5))
            Text(value)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(PadCategory.bass808.glowColor)
        }
    }
}

private struct Push3MatrixPad: View {
    let pad: ProductionPadSpec
    let width: CGFloat
    let height: CGFloat
    let isActive: Bool
    let onPressDown: () -> Void
    let onPressUp: () -> Void

    var body: some View {
        TimelineView(.animation(paused: !isActive)) { context in
            let pulse = isActive ? (0.5 + 0.5 * sin(context.date.timeIntervalSinceReferenceDate * 10)) : 0.0

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: isActive
                                ? [Color.white.opacity(0.9), pad.category.glowColor, pad.category.baseColor]
                                : [pad.category.baseColor.opacity(0.42), pad.category.baseColor.opacity(0.16)],
                            center: .center,
                            startRadius: isActive ? 2 : 6,
                            endRadius: max(width, height) * 0.72
                        )
                    )

                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(
                        isActive ? Color.white.opacity(0.95) : pad.category.glowColor.opacity(0.32),
                        lineWidth: isActive ? 1.5 : 0.8
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "%02d", pad.id))
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.65))
                    Spacer()
                    Text(pad.label)
                        .font(.system(size: 10, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .foregroundStyle(Color.white)
                }
                .padding(6)
            }
            .frame(width: width, height: height)
            .shadow(
                color: isActive ? pad.category.glowColor.opacity(0.85) : .clear,
                radius: isActive ? 10 + 4 * pulse : 0
            )
            .scaleEffect(isActive ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.08), value: isActive)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isActive { onPressDown() }
                    }
                    .onEnded { _ in onPressUp() }
            )
        }
    }
}
