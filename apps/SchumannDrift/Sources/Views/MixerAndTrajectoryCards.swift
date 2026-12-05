import SwiftUI

public struct MixerAndTrajectoryCards: View {
    @Binding public var config: SchumannPresetConfig
    public let onGlossaryTap: (GlossaryTerm) -> Void

    public var body: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("FLIGHT TRAJECTORY")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Aura.cyan)
                    Spacer()
                    glossaryButton(symbol: "C^1")
                }

                Picker("Mode", selection: $config.mode) {
                    ForEach(TrajectoryMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                sliderRow(label: "Start Beat", value: $config.startBeatHz, range: 10.0...20.0, format: "%.1f Hz")
                sliderRow(label: "Target Schumann", value: $config.targetBeatHz, range: 7.0...8.5, format: "%.2f Hz")
                sliderRow(label: "Carrier Freq", value: $config.carrierHz, range: 108.0...256.0, format: "%.0f Hz")
                sliderRow(label: "Descent Window", value: $config.downshiftMinutes, range: 1.0...30.0, format: "%.0f min")
                sliderRow(label: "Anchor Hold", value: $config.anchorMinutes, range: 5.0...60.0, format: "%.0f min")
                if config.mode == .downshiftReverse {
                    sliderRow(label: "Reverse Window", value: $config.reverseMinutes, range: 1.0...30.0, format: "%.0f min")
                }
            }
            .padding(14)
            .background(Aura.glass)
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("SUBSYSTEM MIXER")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Aura.violet)
                    Spacer()
                    glossaryButton(symbol: "f_b")
                }

                sliderRowFloat(label: "Binaural Carrier", value: $config.binauralGain, range: 0.0...1.0)
                sliderRowFloat(label: "Dyadic Drones (7.83x)", value: $config.droneGain, range: 0.0...1.0)
                sliderRowFloat(label: "Pink Noise Floor", value: $config.noiseGain, range: 0.0...0.8)
                sliderRowFloat(label: "Isochronic Pulse", value: $config.isochronicGain, range: 0.0...0.6)

                Toggle(isOn: $config.microJitterEnabled) {
                    Text("Organic Micro-Jitter (±1.5%)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.gray)
                }
                .tint(Aura.cyan)
            }
            .padding(14)
            .background(Aura.glass)
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))
        }
    }

    private func sliderRow(label: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(label)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.gray)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            Slider(value: value, in: range)
                .tint(Aura.cyan)
        }
    }

    private func sliderRowFloat(label: String, value: Binding<Float>, range: ClosedRange<Float>) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(label)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.gray)
                Spacer()
                Text(String(format: "%.2f", value.wrappedValue))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            Slider(value: value, in: range)
                .tint(Aura.violet)
        }
    }

    private func glossaryButton(symbol: String) -> some View {
        Button(action: {
            if let term = GlossaryCatalog.shared.items.first(where: { $0.symbol == symbol }) {
                onGlossaryTap(term)
            }
        }) {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 13))
                .foregroundStyle(Aura.cyan)
        }
    }
}
