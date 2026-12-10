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
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    public init(engine: AuraAudioEngine) {
        self.engine = engine
    }

    // >>> wonderland-soundboard-bank-picker-state >>>
    @State private var selectedBank: SoundboardPresetBank = .sirensNovelty
    // <<< wonderland-soundboard-bank-picker-state <<<

    public var body: some View {
        let setSelection = Binding<Int>(
            get: { selectedSetIndex },
            set: { selectedSetIndex = $0 }
        )

        return ZStack {
            Color.auraVoid.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    headerSelectorSection(setSelection: setSelection)

                    padSectionContainer(setSelection: setSelection)

                    dspConsoleSection
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
        .preferredColorScheme(.dark)
        .task {
            try? engine.startIfNeeded()
        }
    }

    private func headerSelectorSection(setSelection: Binding<Int>) -> some View {
        VStack(spacing: 10) {
            // >>> wonderland-soundboard-bank-picker-ui >>>
            VStack(alignment: .leading, spacing: 6) {
                Picker("Sound Bank", selection: $selectedBank) {
                    ForEach(SoundboardPresetBank.allCases) { bank in
                        Text(bank.rawValue).tag(bank)
                    }
                }
                .pickerStyle(.menu)
                .tint(.auraCyan)
                .onChange(of: selectedBank) { _, newBank in
                    engine.selectPadBank(newBank)
                }
                Text(selectedBank.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.auraCrimson.opacity(0.65), lineWidth: 1)
            )
            // <<< wonderland-soundboard-bank-picker-ui <<<

            HStack(spacing: 6) {
                Text("AURA")
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundColor(.auraCyan)
                Text("SOUNDBOARD")
                    .font(.system(size: 18, weight: .light, design: .monospaced))
                    .foregroundColor(.white)
                Spacer()
                if let recID = engine.activeRecordingPadID {
                    Text("REC #\(recID + 1)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.auraCrimson.opacity(0.35)))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.auraVoid)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selectedSetIndex == 0 ? Color.auraCyan : Color.auraPurple, lineWidth: 1)
            )
        }
    }

    private func padSectionContainer(setSelection: Binding<Int>) -> some View {
        let isBlankBank = selectedBank == .blankRecord
        let pageHeight: CGFloat = isBlankBank ? 330 : 255

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isBlankBank ? "BLANK RECORD PADS" : "PAD CONTROLS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundColor(isBlankBank ? .auraPurple : .auraCyan)
                Spacer()
                HStack(spacing: 6) {
                    setBankButton(title: "A1–A8", index: 0, setSelection: setSelection, activeColor: .auraCyan)
                    setBankButton(title: "B1–B8", index: 1, setSelection: setSelection, activeColor: .auraPurple)
                }
                .frame(width: 132)
            }

            TabView(selection: setSelection) {
                padGridView(forSet: 0).tag(0)
                padGridView(forSet: 1).tag(1)
            }
            .frame(height: pageHeight)
            #if os(iOS)
            .tabViewStyle(.page(indexDisplayMode: .never))
            #else
            .tabViewStyle(.automatic)
            #endif
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.02))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    selectedSetIndex == 0 ? Color.auraCyan.opacity(0.45) : Color.auraPurple.opacity(0.45),
                    lineWidth: 1
                )
        )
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
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(isActive ? activeColor.opacity(0.22) : Color.white.opacity(0.04))
                .foregroundColor(isActive ? activeColor : .gray)
                .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
    }

    private func padGridView(forSet setIndex: Int) -> some View {
        let offset = setIndex * 8
        let accentColor = setIndex == 0 ? Color.auraCyan : Color.auraPurple
        let padIndices = Array(0..<8)

        return LazyVGrid(columns: gridColumns, spacing: 10) {
            ForEach(padIndices, id: \.self) { padIdx in
                let realID = offset + padIdx
                padTileView(realID: realID, accentColor: accentColor)
            }
        }
    }

    @ViewBuilder
    private func blankRecordPlayButton(
        realID: Int,
        hasRecordedBuffer: Bool,
        isPlaying: Bool,
        alignmentLabel: String
    ) -> some View {
        Button {
            engine.triggerPad(id: realID)
        } label: {
            VStack(spacing: 2) {
                Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("PLAY")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .tracking(0.8)
            }
            .frame(width: 42, height: 42)
            .background(
                Circle()
                    .fill(
                        hasRecordedBuffer
                            ? (isPlaying ? Color.auraNeonGreen : Color.auraCyan.opacity(0.18))
                            : Color.white.opacity(0.05)
                    )
            )
            .overlay(
                Circle()
                    .strokeBorder(
                        hasRecordedBuffer
                            ? (isPlaying ? Color.auraNeonGreen : Color.auraCyan.opacity(0.85))
                            : Color.white.opacity(0.16),
                        lineWidth: 1.25
                    )
            )
            .foregroundStyle(
                hasRecordedBuffer
                    ? (isPlaying ? Color.auraVoid : Color.auraCyan)
                    : Color.white.opacity(0.36)
            )
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .center)
        .disabled(!hasRecordedBuffer)
        .accessibilityLabel("Play blank pad \(realID) \(alignmentLabel)")
    }

    private func padTileView(realID: Int, accentColor: Color) -> some View {
        let isRecording = engine.activeRecordingPadID == realID
        let isPlaying = engine.dspController.playingPadIDs.contains(realID)
        let isBlankBank = selectedBank == .blankRecord
        let hasRecordedBuffer = engine.dspController.hasPadBuffer(for: realID)
        let slotCode = realID < 8 ? "A\(realID + 1)" : "B\(realID - 7)"
        let padTitle = isBlankBank
            ? (hasRecordedBuffer ? "\(slotCode) CLIP" : "\(slotCode) BLANK")
            : engine.dspController.padDisplayTitle(for: realID, bank: selectedBank)

        return VStack(spacing: 6) {
            Text(padTitle)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundColor(isPlaying ? .black : (isBlankBank && !hasRecordedBuffer ? .gray : .white))

            if isBlankBank {
                VStack(spacing: 6) {
                    blankRecordPlayButton(
                        realID: realID,
                        hasRecordedBuffer: hasRecordedBuffer,
                        isPlaying: isPlaying,
                        alignmentLabel: "top"
                    )
                    Button {
                        engine.dspController.recordOrStopBlankPad(realID, engine: engine.engine)
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                                .font(.system(size: 11, weight: .semibold))
                            Text(isRecording ? "STOP" : "REC")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .tracking(0.8)
                        }
                        .frame(width: 42, height: 42)
                        .background(
                            Circle()
                                .fill(isRecording ? Color.auraCrimson : Color.auraPurple.opacity(0.2))
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isRecording ? Color.white.opacity(0.9) : Color.auraPurple.opacity(0.85),
                                    lineWidth: 1.25
                                )
                        )
                        .foregroundStyle(Color.white)
                        .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            } else {
                let circleIdleColor = accentColor == Color.auraCyan ? Color.auraPurple : Color.auraNeonGreen
                Button {
                    engine.triggerPad(id: realID)
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("TRIG")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .tracking(0.6)
                    }
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(isPlaying ? Color.auraNeonGreen : circleIdleColor.opacity(0.24))
                    )
                    .overlay(
                        Circle()
                            .stroke(isPlaying ? Color.auraNeonGreen : circleIdleColor.opacity(0.9), lineWidth: 1.5)
                    )
                    .foregroundColor(isPlaying ? .black : circleIdleColor)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(isPlaying ? accentColor.opacity(0.85) : Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    isRecording ? Color.auraCrimson : (isBlankBank ? Color.auraPurple.opacity(0.6) : accentColor.opacity(0.45)),
                    lineWidth: isRecording ? 2 : 1
                )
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
