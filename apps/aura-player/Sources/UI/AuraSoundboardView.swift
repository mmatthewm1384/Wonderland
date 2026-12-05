import SwiftUI

extension Color {
    static let auraVoid = Color(red: 0.02, green: 0.027, blue: 0.04)
    static let auraCrimson = Color(red: 0.69, green: 0.0, blue: 0.251)
    static let auraPurple = Color(red: 0.667, green: 0.0, blue: 1.0)
    static let auraCyan = Color(red: 0.0, green: 0.941, blue: 1.0)
    static let auraNeonGreen = Color(red: 0.0, green: 1.0, blue: 0.4)
}

public struct AuraSoundboardView: View {
    private var engine: AuraAudioEngine
    @State private var selectedSetIndex: Int = 0

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    public init(engine: AuraAudioEngine) {
        self.engine = engine
    }

    public var body: some View {
        let setSelection = Binding<Int>(
            get: { selectedSetIndex },
            set: { selectedSetIndex = $0 }
        )

        return ZStack {
            Color.auraVoid.ignoresSafeArea()

            VStack(spacing: 20) {
                headerSelectorSection(setSelection: setSelection)

                TabView(selection: setSelection) {
                    padGridView(forSet: 0).tag(0)
                    padGridView(forSet: 1).tag(1)
                }
                #if os(iOS)
                .tabViewStyle(.page(indexDisplayMode: .never))
                #else
                .tabViewStyle(.automatic)
                #endif
                .frame(height: 280)

                dspConsoleSection
            }
            .padding(16)
        }
        .preferredColorScheme(.dark)
        .task {
            try? engine.startIfNeeded()
        }
    }

    private func headerSelectorSection(setSelection: Binding<Int>) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text("AURA")
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .foregroundColor(.auraCyan)
                Text("SOUNDBOARD")
                    .font(.system(size: 20, weight: .light, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()

                if engine.activeRecordingPadID != nil {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.auraCrimson)
                            .frame(width: 8, height: 8)
                        Text("REC ACTIVE")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.auraCrimson)
                    }
                }
            }

            HStack(spacing: 0) {
                setBankButton(title: "SET A (Pads 1-8)", index: 0, setSelection: setSelection, activeColor: .auraCyan)
                setBankButton(title: "SET B (Pads 9-16)", index: 1, setSelection: setSelection, activeColor: .auraPurple)
            }
            .background(Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selectedSetIndex == 0 ? Color.auraCyan : Color.auraPurple, lineWidth: 1)
            )
        }
    }

    private func setBankButton(
        title: String,
        index: Int,
        setSelection: Binding<Int>,
        activeColor: Color
    ) -> some View {
        let isActive = setSelection.wrappedValue == index
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                setSelection.wrappedValue = index
            }
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(isActive ? activeColor.opacity(0.2) : Color.clear)
                .foregroundColor(isActive ? activeColor : .gray)
        }
    }

    private func padGridView(forSet setIndex: Int) -> some View {
        let offset = setIndex * 8
        let accentColor = setIndex == 0 ? Color.auraCyan : Color.auraPurple
        let padIndices = Array(0..<8)

        return LazyVGrid(columns: gridColumns, spacing: 12) {
            ForEach(padIndices, id: \.self) { padIdx in
                let realID = offset + padIdx
                padTileView(realID: realID, accentColor: accentColor)
            }
        }
    }

    private func padTileView(realID: Int, accentColor: Color) -> some View {
        let isRecording = engine.activeRecordingPadID == realID
        let isPlaying = engine.dspController.playingPadIDs.contains(realID)
        let padTitle = realID < engine.dspController.pads.count ? engine.dspController.pads[realID].title : "PAD \(realID + 1)"

        return VStack(spacing: 8) {
            Text(padTitle)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .foregroundColor(isPlaying ? .black : .white)

            HStack(spacing: 4) {
                Button {
                    engine.triggerPad(id: realID)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12))
                        .padding(8)
                        .background(isPlaying ? Color.black : accentColor.opacity(0.3))
                        .clipShape(Circle())
                        .foregroundColor(isPlaying ? Color.auraNeonGreen : accentColor)
                }

                Button {
                    engine.toggleMicrophoneRecording(for: realID)
                } label: {
                    Image(systemName: isRecording ? "stop.circle.fill" : "mic.fill")
                        .font(.system(size: 12))
                        .padding(8)
                        .background(isRecording ? Color.auraCrimson : Color.white.opacity(0.1))
                        .clipShape(Circle())
                        .foregroundColor(isRecording ? .white : .gray)
                }
            }
        }
        .frame(height: 115)
        .frame(maxWidth: .infinity)
        .background(isPlaying ? accentColor : Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isRecording ? Color.auraCrimson : accentColor.opacity(0.4), lineWidth: isRecording ? 2 : 1)
        )
    }

    private var dspConsoleSection: some View {
        let rateBinding = Binding<Float>(
            get: { engine.playbackRate },
            set: { engine.playbackRate = $0 }
        )
        let pitchBinding = Binding<Float>(
            get: { engine.pitchShiftCents },
            set: { engine.pitchShiftCents = $0 }
        )

        return VStack(spacing: 12) {
            HStack {
                Text("DSP CONTROL & PARAMETRIC EQ")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.gray)
                Spacer()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(EQPreset.builtIn) { preset in
                        eqPresetButton(preset)
                    }
                }
            }

            VStack(spacing: 8) {
                HStack {
                    Text("RATE: \(String(format: "%.2fx", engine.playbackRate))")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.auraCyan)
                    Slider(value: rateBinding, in: 0.25...4.0)
                        .tint(.auraCyan)
                }

                HStack {
                    Text("PITCH: \(Int(engine.pitchShiftCents)) Cents")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.auraPurple)
                    Slider(value: pitchBinding, in: -2400...2400)
                        .tint(.auraPurple)
                }
            }
            .padding(10)
            .background(Color.white.opacity(0.02))
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    @ViewBuilder
    private func eqPresetButton(_ preset: EQPreset) -> some View {
        let isSelected = engine.activePresetID == preset.id
        Button {
            engine.applyPreset(preset)
        } label: {
            Text(preset.name)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isSelected ? Color.auraPurple.opacity(0.28) : Color.white.opacity(0.05))
                .foregroundStyle(isSelected ? .white : .gray)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }
}
