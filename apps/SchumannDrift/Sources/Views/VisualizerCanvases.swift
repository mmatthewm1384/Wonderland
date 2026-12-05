import SwiftUI

public struct VisualizerCanvases: View {
    public let telemetry: SchumannAudioEngine.EngineTelemetry
    public let config: SchumannPresetConfig

    public var body: some View {
        VStack(spacing: 8) {
            trajectoryCanvas
                .frame(height: 70)
                .background(Aura.glass)
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))

            liveWaveformCanvas
                .frame(height: 120)
                .background(Aura.glass)
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))
        }
    }

    private var trajectoryCanvas: some View {
        Canvas { context, size in
            let totalSec = max(1.0, config.totalDurationMinutes * 60.0)
            let progress = min(1.0, telemetry.sessionElapsedSeconds / totalSec)

            var path = Path()
            let steps = 100
            for i in 0...steps {
                let u = Double(i) / Double(steps)
                let tSec = u * totalSec
                let beat = evaluateBeat(at: tSec)
                let norm = (beat - 7.0) / (15.0 - 7.0)
                let x = CGFloat(u) * size.width
                let y = size.height - (CGFloat(norm) * (size.height - 16) + 8)

                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(path, with: .color(Aura.cyan.opacity(0.6)), lineWidth: 2)

            let headX = CGFloat(progress) * size.width
            var playhead = Path()
            playhead.move(to: CGPoint(x: headX, y: 0))
            playhead.addLine(to: CGPoint(x: headX, y: size.height))
            context.stroke(playhead, with: .color(Aura.crimson), lineWidth: 1.5)
        }
    }

    private var liveWaveformCanvas: some View {
        Canvas { context, size in
            let midY = size.height * 0.5
            let width = size.width

            var pathLeft = Path()
            var pathRight = Path()

            let points = 120
            for i in 0..<points {
                let u = Double(i) / Double(points)
                let x = CGFloat(u) * width
                let waveL = sin(telemetry.instantaneousPhase + u * Double.pi * 4.0)
                let waveR = sin(telemetry.instantaneousPhase * 1.05 + u * Double.pi * 4.0)

                let yL = midY + CGFloat(waveL * 25.0 * telemetry.breathEnvelope)
                let yR = midY + CGFloat(waveR * 25.0 * telemetry.breathEnvelope)

                if i == 0 {
                    pathLeft.move(to: CGPoint(x: x, y: yL))
                    pathRight.move(to: CGPoint(x: x, y: yR))
                } else {
                    pathLeft.addLine(to: CGPoint(x: x, y: yL))
                    pathRight.addLine(to: CGPoint(x: x, y: yR))
                }
            }
            context.stroke(pathLeft, with: .color(Aura.cyan.opacity(0.8)), lineWidth: 1.2)
            context.stroke(pathRight, with: .color(Aura.violet.opacity(0.8)), lineWidth: 1.2)
        }
    }

    private func evaluateBeat(at elapsedSeconds: Double) -> Double {
        let t_down = config.downshiftMinutes * 60.0
        let t_anchor = config.anchorMinutes * 60.0
        let t_rev = config.reverseMinutes * 60.0

        switch config.mode {
        case .downshiftReverse:
            if elapsedSeconds < t_down {
                let u = elapsedSeconds / t_down
                let s = u * u * (3.0 - 2.0 * u)
                return config.startBeatHz + (config.targetBeatHz - config.startBeatHz) * s
            } else if elapsedSeconds < (t_down + t_anchor) {
                return config.targetBeatHz
            } else {
                let u = min(1.0, (elapsedSeconds - t_down - t_anchor) / t_rev)
                let s = u * u * (3.0 - 2.0 * u)
                return config.targetBeatHz + (config.reverseBeatHz - config.targetBeatHz) * s
            }
        case .downshiftOnly:
            if elapsedSeconds < t_down {
                let u = elapsedSeconds / t_down
                let s = u * u * (3.0 - 2.0 * u)
                return config.startBeatHz + (config.targetBeatHz - config.startBeatHz) * s
            } else {
                return config.targetBeatHz
            }
        case .reverseOnly:
            if elapsedSeconds < t_anchor {
                return config.targetBeatHz
            } else {
                let u = min(1.0, (elapsedSeconds - t_anchor) / t_rev)
                let s = u * u * (3.0 - 2.0 * u)
                return config.targetBeatHz + (config.reverseBeatHz - config.targetBeatHz) * s
            }
        }
    }
}
