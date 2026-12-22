import Combine
import SwiftUI

public struct SchumannDriftView: View {
    @State private var config = ConfigStore.shared.load()
    @State private var telemetry = SchumannAudioEngine.shared.currentTelemetry
    @State private var isPlaying = false
    @State private var selectedGlossaryTerm: GlossaryTerm?
    @State private var showLedgerSheet = false

    private let timer = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    public init() {}

    public var body: some View {
        ZStack {
            Aura.obsidian.ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Aura.glass.opacity(0.85))
                    .overlay(Divider().background(Aura.borderline), alignment: .bottom)

                ScrollView {
                    VStack(spacing: 16) {
                        TelemetryCards(telemetry: telemetry, config: config)

                        VisualizerCanvases(telemetry: telemetry, config: config)
                            .frame(height: 200)

                        MixerAndTrajectoryCards(
                            config: $config,
                            onGlossaryTap: { term in
                                selectedGlossaryTerm = term
                            }
                        )

                        RecipeLedgerCard(
                            config: config,
                            onViewLedger: { showLedgerSheet = true }
                        )

                        GlossarySectionView(
                            onSelectTerm: { term in
                                selectedGlossaryTerm = term
                            }
                        )
                    }
                    .padding(16)
                }

                transportFooter
                    .padding(16)
                    .background(Aura.glass)
                    .overlay(Divider().background(Aura.borderline), alignment: .top)
            }
        }
        .onReceive(timer) { _ in
            telemetry = SchumannAudioEngine.shared.currentTelemetry
            isPlaying = telemetry.isPlaying
        }
        .sheet(item: $selectedGlossaryTerm) { term in
            GlossaryDetailSheet(term: term)
        }
        .sheet(isPresented: $showLedgerSheet) {
            SessionLedgerView()
        }
    }

    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("SCHUMANN DRIFT")
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(Aura.cyan)
                Text("Autonomous Neuroacoustic Entrainment")
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(.gray)
            }
            Spacer()
            baselineResetButton
            Button(action: {
                SchumannAudioEngine.shared.runCalibrationTone()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "ear.and.waveform")
                        .font(.system(size: 11))
                    Text("CALIBRATE L/R")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                }
                .foregroundStyle(Aura.amber)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Aura.amber.opacity(0.12))
                .cornerRadius(6)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Aura.amber.opacity(0.4), lineWidth: 1))
            }
        }
    }

    private var transportFooter: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                let current = Int(telemetry.sessionElapsedSeconds)
                let total = Int(config.totalDurationMinutes * 60)
                Text(String(format: "%02d:%02d / %02d:%02d", current / 60, current % 60, total / 60, total % 60))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                Text(config.mode.badgeLabel)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(Aura.violet)
            }

            Spacer()

            Button(action: {
                if isPlaying {
                    SchumannAudioEngine.shared.stop(completed: false)
                } else {
                    ConfigStore.shared.save(config)
                    SchumannAudioEngine.shared.configure(with: config)
        SchumannAudioEngine.shared.resetTrajectoryClock()
                    try? SchumannAudioEngine.shared.start()
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                    Text(isPlaying ? "HALT ENGINE" : "ENGAGE DRIFT")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(isPlaying ? Aura.crimson : Aura.glass)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isPlaying ? Aura.crimson : Aura.cyan, lineWidth: 1.5)
                )
            }
        }
    }

    // MARK: - Baseline Auto-Align

    private let baseline = SchumannBaseline.standard

    private var currentBaselineSnapshot: SchumannBaseline {
        SchumannBaseline(
            modeIndex: config.mode == .downshiftReverse ? 0 : (config.mode == .downshiftOnly ? 1 : 2),
            startBeatHz: config.startBeatHz,
            targetSchumannHz: config.targetBeatHz,
            carrierFreqHz: config.carrierHz,
            descentMinutes: config.downshiftMinutes,
            anchorMinutes: config.anchorMinutes,
            reverseMinutes: config.reverseMinutes,
            binauralCarrier: Double(config.binauralGain),
            dyadicDrones: Double(config.droneGain),
            pinkNoiseFloor: Double(config.noiseGain),
            isochronicPulse: Double(config.isochronicGain)
        )
    }

    private var isDriftedFromBaseline: Bool {
        let cur = currentBaselineSnapshot
        let eps = 1e-4
        let trajectoryDrifted = cur.modeIndex != baseline.modeIndex
            || abs(cur.startBeatHz - baseline.startBeatHz) > eps
            || abs(cur.targetSchumannHz - baseline.targetSchumannHz) > eps
            || abs(cur.carrierFreqHz - baseline.carrierFreqHz) > eps
            || abs(cur.descentMinutes - baseline.descentMinutes) > eps
            || abs(cur.anchorMinutes - baseline.anchorMinutes) > eps
            || abs(cur.reverseMinutes - baseline.reverseMinutes) > eps
        let mixerDrifted = abs(cur.binauralCarrier - baseline.binauralCarrier) > eps
            || abs(cur.dyadicDrones - baseline.dyadicDrones) > eps
            || abs(cur.pinkNoiseFloor - baseline.pinkNoiseFloor) > eps
            || abs(cur.isochronicPulse - baseline.isochronicPulse) > eps
        return trajectoryDrifted || mixerDrifted
    }

    private func applyBaselineValues() {
        config.mode = .downshiftReverse
        config.startBeatHz = baseline.startBeatHz
        config.targetBeatHz = baseline.targetSchumannHz
        config.carrierHz = baseline.carrierFreqHz
        config.downshiftMinutes = baseline.descentMinutes
        config.anchorMinutes = baseline.anchorMinutes
        config.reverseMinutes = baseline.reverseMinutes
        config.binauralGain = Float(baseline.binauralCarrier)
        config.droneGain = Float(baseline.dyadicDrones)
        config.noiseGain = Float(baseline.pinkNoiseFloor)
        config.isochronicGain = Float(baseline.isochronicPulse)
    }

    private func alignToBaseline(animated: Bool = true) {
        if animated {
            withAnimation(.easeInOut(duration: 0.35)) {
                applyBaselineValues()
            }
        } else {
            applyBaselineValues()
        }
        ConfigStore.shared.save(config)
    }

    private var baselinePillFill: Color {
        isDriftedFromBaseline ? Color.red.opacity(0.22) : Color.white.opacity(0.06)
    }

    private var baselinePillStroke: Color {
        isDriftedFromBaseline ? Color.red : Color.white.opacity(0.16)
    }

    private var baselineResetButton: some View {
        Button(action: { alignToBaseline(animated: true) }) {
            Label("BASELINE", systemImage: "arrow.counterclockwise")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(baselinePillFill, in: Capsule())
                .overlay(Capsule().stroke(baselinePillStroke, lineWidth: 1))
                .foregroundStyle(isDriftedFromBaseline ? Color.white : Color.white.opacity(0.45))
        }
        .disabled(!isDriftedFromBaseline)
        .accessibilityLabel("Reset trajectory and mixer to baseline")
    }
}
