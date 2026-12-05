import SwiftUI

public struct TelemetryCards: View {
    public let telemetry: SchumannAudioEngine.EngineTelemetry
    public let config: SchumannPresetConfig

    public var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            telemetryTile(
                title: "ACTIVE BEAT",
                value: String(format: "%.2f Hz", telemetry.activeBeatHz),
                target: String(format: "Target: %.2f Hz", config.targetBeatHz),
                color: Aura.cyan
            )
            telemetryTile(
                title: "CARRIER FOCUS",
                value: String(format: "%.1f Hz", telemetry.activeCarrierHz),
                target: "ISO 226 Compensated",
                color: Aura.violet
            )
            telemetryTile(
                title: "BREATH COHERENCE",
                value: String(format: "%.1f BPM", config.breathPaceBpm),
                target: String(format: "Env: %.2fx", telemetry.breathEnvelope),
                color: Aura.emerald
            )
            telemetryTile(
                title: "OUTPUT BUS",
                value: String(format: "%.1f dBFS", telemetry.outputRmsDb),
                target: "Ceiling: -1.0 dB",
                color: Aura.amber
            )
        }
    }

    private func telemetryTile(title: String, value: String, target: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(.gray)
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
            Text(target)
                .font(.system(size: 9, weight: .regular, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Aura.glass)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))
    }
}
