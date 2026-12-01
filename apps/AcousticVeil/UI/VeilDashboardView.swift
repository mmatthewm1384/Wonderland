import SwiftUI
import AVFoundation
import Speech

struct VeilDashboardView: View {
    @StateObject private var engine = AudioVeilEngine()
    @StateObject private var speech = SpeechGateCoordinator()
    @StateObject private var vault = CrystalVaultStore()

    @State private var didWireCallbacks = false
    @State private var permissionAlertMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    headerCard
                    telemetryStrip
                    waveformCard
                    attenuationCard
                    vadCard
                    archiveSection
                }
                .padding()
            }
            .background(AuraPalette.obsidian.ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            wireCoordinatorsIfNeeded()
        }
        .alert("PERMISSION REQUIRED", isPresented: Binding(
            get: { permissionAlertMessage != nil },
            set: { if !$0 { permissionAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { permissionAlertMessage = nil }
        } message: {
            Text(permissionAlertMessage ?? "")
        }
    }

    private func wireCoordinatorsIfNeeded() {
        guard !didWireCallbacks else { return }
        didWireCallbacks = true

        engine.onAudioBuffer = { [weak speech] buffer in
            print("[UI] toggleArmState armed=\(engine.isArmed)")
        Task { @MainActor in
                speech?.append(buffer: buffer)
            }
        }

        engine.onCaptureSealed = { [weak speech, weak vault] segment in
            Task {
                let transcript = speech?.endWindowAndConsumeTranscript() ?? "[Transcript unavailable]"
                _ = vault?.seal(segment: segment, transcript: transcript)
            }
        }
    }

    private func toggleArmState() {
        if engine.isArmed {
            engine.disarm()
            speech.endWindow()
            vault.stopPlayback()
            return
        }

        Task {
            let micOK = await AVAudioApplication.requestRecordPermission()
            guard micOK else {
                permissionAlertMessage = "Microphone permission is required to capture local audio."
                return
            }

            do {
                try engine.arm()
                if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
                    _ = await withCheckedContinuation { continuation in
                        SFSpeechRecognizer.requestAuthorization { status in
                            continuation.resume(returning: status)
                        }
                    }
                }
                if engine.autoGateEnabled == false {
                    speech.beginWindow()
                }
            } catch {
                permissionAlertMessage = "Failed to arm Acoustic Veil: \(error.localizedDescription)"
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ACOUSTIC VEIL // iOS")
                        .font(.system(.headline, design: .monospaced))
                        .foregroundColor(.white)
                    Text(engine.statusMessage)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundColor(engine.isCapturing ? AuraPalette.crimson : AuraPalette.green)
                }
                Spacer()
                Button(action: toggleArmState) {
                    Text(engine.isArmed ? "DISARM" : "ARM VEIL")
                        .font(.system(.caption, design: .monospaced).bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(engine.isArmed ? AuraPalette.crimson : AuraPalette.cyan.opacity(0.18))
                        .foregroundColor(engine.isArmed ? .white : AuraPalette.cyan)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(engine.isArmed ? AuraPalette.crimson : AuraPalette.cyan, lineWidth: 1)
                        )
                        .cornerRadius(6)
                }
            }

            HStack(spacing: 10) {
                Button(action: {
                    if engine.isCapturing {
                        engine.sealCapture()
                    } else {
                        speech.beginWindow()
                        engine.beginManualCapture()
                    }
                }) {
                    Text(engine.isCapturing ? "SEAL CAPTURE" : "MANUAL CAPTURE")
                        .font(.system(.caption2, design: .monospaced).bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(engine.isCapturing ? AuraPalette.crimson.opacity(0.25) : AuraPalette.obsidian)
                        .foregroundColor(engine.isCapturing ? AuraPalette.crimson : .white)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(AuraPalette.border, lineWidth: 1))
                        .cornerRadius(6)
                }
                .disabled(!engine.isArmed)

                Button(action: { engine.isTestSignalEnabled.toggle() }) {
                    Text(engine.isTestSignalEnabled ? "STOP TEST SIGNAL" : "TEST SIGNAL")
                        .font(.system(.caption2, design: .monospaced).bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(engine.isTestSignalEnabled ? AuraPalette.violet.opacity(0.25) : AuraPalette.obsidian)
                        .foregroundColor(AuraPalette.violet)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(AuraPalette.violet.opacity(0.6), lineWidth: 1))
                        .cornerRadius(6)
                }
                .disabled(!engine.isArmed)
            }
        }
        .padding()
        .background(AuraPalette.surface)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AuraPalette.border, lineWidth: 1))
        .cornerRadius(10)
    }

    private var telemetryStrip: some View {
        HStack(spacing: 8) {
            metricBox(
                label: "PEAK dBFS",
                value: String(format: "%.1f", engine.peakDBFS),
                accent: engine.peakDBFS >= engine.vadThresholdDB ? AuraPalette.crimson : AuraPalette.cyan
            )
            metricBox(
                label: "RMS dBFS",
                value: String(format: "%.1f", engine.rmsDBFS),
                accent: .white
            )
            metricBox(
                label: "RATE",
                value: "\(Int(engine.sampleRate / 1000))kHz",
                accent: AuraPalette.green
            )
        }
    }

    private func metricBox(label: String, value: String, accent: Color) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(.gray)
            Text(value)
                .font(.system(.subheadline, design: .monospaced).bold())
                .foregroundColor(accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(AuraPalette.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(AuraPalette.border, lineWidth: 1))
        .cornerRadius(8)
    }

    private var waveformCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("WAVEFORM & 500ms PRE-ROLL")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(.gray)
                Spacer()
                Text(engine.policy.isLiveMonitorMuted ? "LIVE MON: MUTED" : "LIVE MON: ATTENUATED")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(engine.policy.isLiveMonitorMuted ? AuraPalette.crimson : AuraPalette.green)
            }

            Canvas { context, size in
                let midY = size.height * 0.5
                var path = Path()
                for (index, sample) in engine.waveformSamples.enumerated() {
                    let x = CGFloat(index) / CGFloat(max(1, engine.waveformSamples.count - 1)) * size.width
                    let y = midY - CGFloat(sample) * (size.height * 0.42)
                    if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                context.stroke(
                    path,
                    with: .color(engine.isCapturing ? AuraPalette.crimson : AuraPalette.cyan),
                    lineWidth: 1.5
                )
            }
            .frame(height: 110)
            .background(AuraPalette.obsidian)
            .cornerRadius(6)

            if !speech.liveTranscript.isEmpty {
                Text(speech.liveTranscript)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(AuraPalette.green)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AuraPalette.obsidian)
                    .cornerRadius(6)
            }
        }
        .padding()
        .background(AuraPalette.surface)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AuraPalette.border, lineWidth: 1))
        .cornerRadius(10)
    }

    private var attenuationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("OUTPUT MONITOR & ATTENUATION")
                .font(.system(.caption2, design: .monospaced).bold())
                .foregroundColor(AuraPalette.cyan)

            VStack(spacing: 6) {
                HStack {
                    Text("LIVE VOICE MONITOR")
                        .font(.system(.caption2, design: .monospaced))
                    Spacer()
                    Button(action: {
                        engine.policy.isLiveMonitorMuted.toggle()
                        engine.applyAttenuationPolicy()
                    }) {
                        let muted = engine.policy.isLiveMonitorMuted || engine.policy.liveMonitorGain == 0
                        Text(muted ? "MUTED (0%)" : "\(Int(engine.policy.liveMonitorGain * 100))%")
                            .font(.system(.caption2, design: .monospaced).bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(muted ? AuraPalette.crimson.opacity(0.25) : AuraPalette.green.opacity(0.2))
                            .foregroundColor(muted ? AuraPalette.crimson : AuraPalette.green)
                            .cornerRadius(4)
                    }
                }
                Slider(value: $engine.policy.liveMonitorGain, in: 0...1) { _ in
                    if engine.policy.liveMonitorGain > 0 {
                        engine.policy.isLiveMonitorMuted = false
                    }
                    engine.applyAttenuationPolicy()
                }
                .tint(AuraPalette.cyan)
            }

            Divider().background(AuraPalette.border)

            VStack(spacing: 6) {
                HStack {
                    Text("ARCHIVE REPLAY GAIN")
                        .font(.system(.caption2, design: .monospaced))
                    Spacer()
                    Button(action: {
                        engine.policy.isArchiveMuted.toggle()
                        vault.applyAttenuation(policy: engine.policy)
                    }) {
                        let muted = engine.policy.isArchiveMuted || engine.policy.archivePlaybackGain == 0
                        Text(muted ? "MUTED (0%)" : "\(Int(engine.policy.archivePlaybackGain * 100))%")
                            .font(.system(.caption2, design: .monospaced).bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(muted ? AuraPalette.crimson.opacity(0.25) : AuraPalette.violet.opacity(0.2))
                            .foregroundColor(muted ? AuraPalette.crimson : AuraPalette.violet)
                            .cornerRadius(4)
                    }
                }
                Slider(value: $engine.policy.archivePlaybackGain, in: 0...1) { _ in
                    if engine.policy.archivePlaybackGain > 0 {
                        engine.policy.isArchiveMuted = false
                    }
                    vault.applyAttenuation(policy: engine.policy)
                }
                .tint(AuraPalette.violet)
            }
        }
        .padding()
        .background(AuraPalette.surface)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AuraPalette.border, lineWidth: 1))
        .cornerRadius(10)
    }

    private var vadCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("VAD AUTO-GATE")
                    .font(.system(.caption2, design: .monospaced).bold())
                    .foregroundColor(.white)
                Spacer()
                Toggle("", isOn: $engine.autoGateEnabled)
                    .labelsHidden()
                    .tint(AuraPalette.crimson)
            }

            HStack {
                Text("THRESHOLD: \(Int(engine.vadThresholdDB)) dBFS")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(.gray)
                Spacer()
                Slider(value: $engine.vadThresholdDB, in: -65...(-10), step: 1)
                    .frame(width: 170)
                    .tint(AuraPalette.crimson)
            }

            HStack {
                Text(String(format: "TAIL HANGOVER: %.1fs", engine.hangoverSeconds))
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(.gray)
                Spacer()
                Slider(value: $engine.hangoverSeconds, in: 0.5...3.0, step: 0.1)
                    .frame(width: 170)
                    .tint(AuraPalette.cyan)
            }
        }
        .padding()
        .background(AuraPalette.surface)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(AuraPalette.border, lineWidth: 1))
        .cornerRadius(10)
    }

    private var archiveSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SEALED VOICE CRYSTALS (\(vault.crystals.count))")
                .font(.system(.caption2, design: .monospaced).bold())
                .foregroundColor(.gray)

            if let errorMsg = vault.lastErrorMessage {
                Text(errorMsg)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundColor(AuraPalette.crimson)
            }

            if vault.crystals.isEmpty {
                Text("No sealed voice captures yet. Arm Veil and trigger TEST SIGNAL or speak.")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.gray)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AuraPalette.surface)
                    .cornerRadius(8)
            } else {
                ForEach(vault.crystals) { crystal in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(crystal.createdAt, style: .time)
                                .font(.system(.caption2, design: .monospaced).bold())
                                .foregroundColor(AuraPalette.cyan)
                            Text(String(format: "• %.1fs • %.1f dBFS", crystal.duration, crystal.peakDBFS))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(.gray)
                            Spacer()
                            Button(action: { vault.togglePlayback(for: crystal, policy: engine.policy) }) {
                                Image(systemName: vault.playingCrystalID == crystal.id ? "stop.fill" : "play.fill")
                                    .foregroundColor(AuraPalette.green)
                            }
                            ShareLink(item: vault.fileURL(for: crystal)) {
                                Image(systemName: "square.and.arrow.up")
                                    .foregroundColor(AuraPalette.cyan)
                            }
                            .padding(.leading, 8)
                            Button(action: { vault.delete(crystal) }) {
                                Image(systemName: "trash")
                                    .foregroundColor(AuraPalette.crimson)
                            }
                            .padding(.leading, 8)
                        }

                        Text(crystal.transcript)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(.white)

                        Text("SHA-256: \(crystal.sha256Hex.prefix(16))…")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.gray)
                    }
                    .padding()
                    .background(AuraPalette.surface)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(AuraPalette.border, lineWidth: 1))
                    .cornerRadius(8)
                }
            }
        }
    }
}
