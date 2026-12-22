import Foundation
import AVFoundation
import os

public struct DspEngineParams: Sendable {
    public var currentBeatHz: Double = 14.1
    public var carrierHz: Double = 174.0
    public var binauralGain: Float = 0.65
    public var droneGain: Float = 0.35
    public var noiseGain: Float = 0.20
    public var isochronicGain: Float = 0.25
    public var breathPaceHz: Double = 0.09166667
    public var microJitterAmp: Double = 0.015
    public var isCalibrating: Bool = false
    public var calibrationLeftTone: Bool = true
    public var sleepTaperMultiplier: Float = 1.0
    public var droneSpectralBrightening: Float = 0.0
}

public final class AtomicDspConduit: @unchecked Sendable {
    private let lockPtr: UnsafeMutablePointer<os_unfair_lock_s>
    private var params = DspEngineParams()

    public init() {
        lockPtr = UnsafeMutablePointer<os_unfair_lock_s>.allocate(capacity: 1)
        lockPtr.initialize(to: os_unfair_lock_s())
    }

    deinit {
        lockPtr.deinitialize(count: 1)
        lockPtr.deallocate()
    }

    public func update(_ block: (inout DspEngineParams) -> Void) {
        os_unfair_lock_lock(lockPtr)
        defer { os_unfair_lock_unlock(lockPtr) }
        block(&params)
    }

    public func snapshot() -> DspEngineParams {
        os_unfair_lock_lock(lockPtr)
        defer { os_unfair_lock_unlock(lockPtr) }
        return params
    }
}

public struct BiquadNotch: Sendable {
    public var b0: Double = 1.0
    public var b1: Double = 0.0
    public var b2: Double = 0.0
    public var a1: Double = 0.0
    public var a2: Double = 0.0
    public var z1_L: Double = 0.0
    public var z2_L: Double = 0.0
    public var z1_R: Double = 0.0
    public var z2_R: Double = 0.0

    public init() {}

    public mutating func configurePeaking(sampleRate: Double, centerFreq: Double, gainDb: Double = -5.0, q: Double = 2.5) {
        let f0 = max(20.0, min(centerFreq, sampleRate * 0.45))
        let w0 = 2.0 * Double.pi * f0 / sampleRate
        let alpha = sin(w0) / (2.0 * q)
        let A = pow(10.0, gainDb / 40.0)

        let a0_inv = 1.0 / (1.0 + alpha / A)
        b0 = (1.0 + alpha * A) * a0_inv
        b1 = (-2.0 * cos(w0)) * a0_inv
        b2 = (1.0 - alpha * A) * a0_inv
        a1 = (-2.0 * cos(w0)) * a0_inv
        a2 = (1.0 - alpha / A) * a0_inv
    }

    @inline(__always)
    public mutating func process(left: Double, right: Double) -> (Double, Double) {
        let outL = b0 * left + z1_L
        z1_L = b1 * left - a1 * outL + z2_L
        z2_L = b2 * left - a2 * outL

        let outR = b0 * right + z1_R
        z1_R = b1 * right - a1 * outR + z2_R
        z2_R = b2 * right - a2 * outR

        return (outL, outR)
    }
}

public struct PinkNoiseGenerator: Sendable {
    private var b0: Double = 0.0
    private var b1: Double = 0.0
    private var b2: Double = 0.0
    private var b3: Double = 0.0
    private var b4: Double = 0.0
    private var b5: Double = 0.0
    private var b6: Double = 0.0
    private var seed: UInt64 = 88172645463325252

    public init(seed: UInt64 = 88172645463325252) {
        self.seed = seed == 0 ? 88172645463325252 : seed
    }

    @inline(__always)
    private mutating func fastUniform() -> Double {
        seed ^= seed << 7
        seed ^= seed >> 9
        return (Double(seed & 0xFFFFFFFF) / 4294967296.0) * 2.0 - 1.0
    }

    @inline(__always)
    public mutating func tick() -> Double {
        let white = fastUniform()
        b0 = 0.99886 * b0 + white * 0.0555179
        b1 = 0.99332 * b1 + white * 0.0750759
        b2 = 0.96900 * b2 + white * 0.1538520
        b3 = 0.86650 * b3 + white * 0.3104856
        b4 = 0.55000 * b4 + white * 0.5329522
        b5 = -0.7616 * b5 - white * 0.0168980
        let pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362
        b6 = white * 0.115926
        return pink * 0.11
    }
}

public final class SchumannAudioEngine: @unchecked Sendable {
    public static let shared = SchumannAudioEngine()

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    public let conduit = AtomicDspConduit()

    public struct EngineTelemetry: Sendable {
        public var activeBeatHz: Double = 14.1
        public var activeCarrierHz: Double = 174.0
        public var instantaneousPhase: Double = 0.0
        public var isochronicEnvelope: Double = 1.0
        public var breathEnvelope: Double = 1.0
        public var outputRmsDb: Float = -60.0
        public var sessionElapsedSeconds: Double = 0.0
        public var isPlaying: Bool = false
    }

    private let telemetryLockPtr: UnsafeMutablePointer<os_unfair_lock_s>
    private var telemetryState = EngineTelemetry()
    private var interruptionObserver: NSObjectProtocol?
    private var shouldResumeAfterInterruption = false

    public var currentTelemetry: EngineTelemetry {
        os_unfair_lock_lock(telemetryLockPtr)
        defer { os_unfair_lock_unlock(telemetryLockPtr) }
        return telemetryState
    }

    private func setTelemetry(_ updateBlock: (inout EngineTelemetry) -> Void) {
        os_unfair_lock_lock(telemetryLockPtr)
        defer { os_unfair_lock_unlock(telemetryLockPtr) }
        updateBlock(&telemetryState)
    }

    private var currentConfig: SchumannPresetConfig = .factoryDefault
    private var sessionStartTime: Date?
    private var elapsedTimer: Timer?
    private var priorSegmentDurationSeconds: Double = 0.0
    private var trajectoryResetCount: Int = 0
    private var calibrationTimer: Timer?

    private init() {
        telemetryLockPtr = UnsafeMutablePointer<os_unfair_lock_s>.allocate(capacity: 1)
        telemetryLockPtr.initialize(to: os_unfair_lock_s())
        configureAudioSession()
        installInterruptionObserver()
    }

    deinit {
        if let observer = interruptionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        telemetryLockPtr.deinitialize(count: 1)
        telemetryLockPtr.deallocate()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers, .allowBluetoothA2DP, .allowAirPlay]
            )
            try session.setPreferredSampleRate(48000.0)
            try session.setPreferredIOBufferDuration(0.0053)
            try session.setActive(true)
        } catch {
            print("[SchumannAudioEngine] Session configuration error: \(error)")
        }
    }

    private func installInterruptionObserver() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            guard let self = self,
                  let userInfo = notification.userInfo,
                  let typeRaw = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else {
                return
            }

            switch type {
            case .began:
                let wasPlaying = self.currentTelemetry.isPlaying
                self.shouldResumeAfterInterruption = wasPlaying
                if wasPlaying {
                    self.stop(completed: false)
                }
            case .ended:
                guard self.shouldResumeAfterInterruption else { return }
                self.shouldResumeAfterInterruption = false
                let optsRaw = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                let opts = AVAudioSession.InterruptionOptions(rawValue: optsRaw)
                if opts.contains(.shouldResume) {
                    self.configureAudioSession()
                    try? self.start()
                }
            @unknown default:
                break
            }
        }
    }

    public func configure(with config: SchumannPresetConfig) {
        currentConfig = config
        conduit.update { p in
            p.currentBeatHz = config.startBeatHz
            p.carrierHz = config.carrierHz
            p.binauralGain = config.binauralGain
            p.droneGain = config.droneGain
            p.noiseGain = config.noiseGain
            p.isochronicGain = config.isochronicGain
            p.breathPaceHz = config.breathPaceBpm / 60.0
            p.microJitterAmp = config.microJitterEnabled ? 0.015 : 0.0
        }
    }

    public func resetTrajectoryClock() {
        guard engine.isRunning else { return }
        let now = Date()
        let completedSegment = sessionStartTime.map { max(0.0, now.timeIntervalSince($0)) } ?? 0.0
        priorSegmentDurationSeconds += completedSegment
        trajectoryResetCount += 1
        sessionStartTime = now
        setTelemetry { t in
            t.sessionElapsedSeconds = 0.0
        }
        conduit.update { p in
            p.currentBeatHz = currentConfig.startBeatHz
            p.sleepTaperMultiplier = 1.0
        }
        evaluateTrajectory(elapsedSeconds: 0.0)
    }

    public func start() throws {
        configureAudioSession()
        if engine.isRunning { return }

        let sampleRate: Double = 48000.0
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!

        var phi_L: Double = 0.0
        var phi_R: Double = 0.0
        var phi_drone1: Double = 0.0
        var phi_drone2: Double = 0.0
        var phi_drone3: Double = 0.0
        var phi_drone4: Double = 0.0
        var phi_iso: Double = 0.0
        var phi_breath: Double = 0.0
        var phi_itd: Double = 0.0

        var pinkGen = PinkNoiseGenerator()
        var notchFilter = BiquadNotch()
        var lastNotchCarrier: Double = 0.0

        let conduitRef = self.conduit
        let twoPi = 2.0 * Double.pi

        sourceNode = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard ablPointer.count >= 2,
                  let leftBuffer = ablPointer[0].mData?.assumingMemoryBound(to: Float.self),
                  let rightBuffer = ablPointer[1].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }

            let params = conduitRef.snapshot()
            let gainTauSeconds: Double = 0.025
            let gainAlpha: Double = 1.0 - exp(-1.0 / (sampleRate * gainTauSeconds))
            var smoothBinGain: Double = Double(params.binauralGain)
            var smoothDroneGain: Double = Double(params.droneGain)
            var smoothNoiseGain: Double = Double(params.noiseGain)
            var smoothIsoGain: Double = Double(params.isochronicGain)
            let fcClamped = max(108.0, min(params.carrierHz, 256.0))
            let carrierLoudnessCorrection = Float(pow(108.0 / fcClamped, 0.42))

            if abs(params.carrierHz - lastNotchCarrier) > 0.5 {
                notchFilter.configurePeaking(sampleRate: sampleRate, centerFreq: params.carrierHz, gainDb: -5.0, q: 2.5)
                lastNotchCarrier = params.carrierHz
            }

            var sumSquares: Float = 0.0
            let dt = 1.0 / sampleRate

            let f_beat = params.currentBeatHz
            let f_carrier = params.carrierHz
            let f_L = max(1.0, f_carrier - (f_beat * 0.5))
            let f_R = max(1.0, f_carrier + (f_beat * 0.5))

            let droneF1 = 31.32
            let droneF2 = 62.64
            let droneF3 = 125.28
            let droneF4 = 250.56

            for frame in 0..<Int(frameCount) {
                let jitterL = 1.0 + (Double((frame % 3) - 1) * params.microJitterAmp * 0.3)
                let jitterR = 1.0 + (Double(((frame + 1) % 3) - 1) * params.microJitterAmp * 0.3)

                smoothBinGain += (Double(params.binauralGain) - smoothBinGain) * gainAlpha
                let sL_bin = sin(phi_L) * (smoothBinGain * Double(carrierLoudnessCorrection))
                let sR_bin = sin(phi_R) * (smoothBinGain * Double(carrierLoudnessCorrection))

                phi_L += (twoPi * f_L * jitterL) * dt
                if phi_L >= twoPi { phi_L -= twoPi }

                phi_R += (twoPi * f_R * jitterR) * dt
                if phi_R >= twoPi { phi_R -= twoPi }

                let itdShift = sin(phi_itd) * 0.000220 * twoPi * droneF4
                phi_itd += (twoPi * 0.03) * dt
                if phi_itd >= twoPi { phi_itd -= twoPi }

                let d1 = sin(phi_drone1) * 0.45
                let d2 = sin(phi_drone2) * 0.30
                let d3 = sin(phi_drone3) * (0.15 + Double(params.droneSpectralBrightening * 0.15))
                let d4_L = sin(phi_drone4) * (0.10 + Double(params.droneSpectralBrightening * 0.20))
                let d4_R = sin(phi_drone4 + itdShift) * (0.10 + Double(params.droneSpectralBrightening * 0.20))

                phi_drone1 += (twoPi * droneF1) * dt
                if phi_drone1 >= twoPi { phi_drone1 -= twoPi }
                phi_drone2 += (twoPi * droneF2) * dt
                if phi_drone2 >= twoPi { phi_drone2 -= twoPi }
                phi_drone3 += (twoPi * droneF3) * dt
                if phi_drone3 >= twoPi { phi_drone3 -= twoPi }
                phi_drone4 += (twoPi * droneF4) * dt
                if phi_drone4 >= twoPi { phi_drone4 -= twoPi }

                smoothDroneGain += (Double(params.droneGain) - smoothDroneGain) * gainAlpha
                let droneTotalL = (d1 + d2 + d3 + d4_L) * smoothDroneGain
                let droneTotalR = (d1 + d2 + d3 + d4_R) * smoothDroneGain

                let rawPink = pinkGen.tick()
                let (notchedL, notchedR) = notchFilter.process(left: rawPink, right: rawPink)

                let isochronicWindow = 0.5 * (1.0 - cos(phi_iso))
                smoothIsoGain += (Double(params.isochronicGain) - smoothIsoGain) * gainAlpha
                let isochronicMod = (1.0 - smoothIsoGain) + (isochronicWindow * smoothIsoGain)

                phi_iso += (twoPi * f_beat) * dt
                if phi_iso >= twoPi { phi_iso -= twoPi }

                smoothNoiseGain += (Double(params.noiseGain) - smoothNoiseGain) * gainAlpha
                let finalNoiseL = notchedL * smoothNoiseGain * isochronicMod
                let finalNoiseR = notchedR * smoothNoiseGain * isochronicMod

                let breathMod = 1.0 + 0.11 * sin(phi_breath)
                phi_breath += (twoPi * params.breathPaceHz) * dt
                if phi_breath >= twoPi { phi_breath -= twoPi }

                var outL = Float((sL_bin + droneTotalL + finalNoiseL) * breathMod * Double(params.sleepTaperMultiplier))
                var outR = Float((sR_bin + droneTotalR + finalNoiseR) * breathMod * Double(params.sleepTaperMultiplier))

                if params.isCalibrating {
                    if params.calibrationLeftTone {
                        outL = Float(sin(phi_L * 440.0 / f_L)) * 0.4
                        outR = 0.0
                    } else {
                        outL = 0.0
                        outR = Float(sin(phi_R * 554.37 / f_R)) * 0.4
                    }
                }

                let ceiling: Float = 0.89125
                outL = max(-ceiling, min(ceiling, outL))
                outR = max(-ceiling, min(ceiling, outR))

                leftBuffer[frame] = outL
                rightBuffer[frame] = outR

                sumSquares += (outL * outL + outR * outR) * 0.5
            }

            let rms = sqrt(sumSquares / Float(frameCount))
            let rmsDb = rms > 0.000001 ? 20.0 * log10(rms) : -100.0

            self?.setTelemetry { t in
                t.activeBeatHz = params.currentBeatHz
                t.activeCarrierHz = params.carrierHz
                t.instantaneousPhase = phi_L
                t.isochronicEnvelope = 0.5 * (1.0 - cos(phi_iso))
                t.breathEnvelope = 1.0 + 0.11 * sin(phi_breath)
                t.outputRmsDb = rmsDb
            }

            return noErr
        }

        if let node = sourceNode {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            try engine.start()
            priorSegmentDurationSeconds = 0.0
            trajectoryResetCount = 0
            sessionStartTime = Date()
            startTrajectoryTracker()
        }
    }

    public func stop(completed: Bool = false) {
        engine.stop()
        if let node = sourceNode {
            engine.detach(node)
            sourceNode = nil
        }
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        calibrationTimer?.invalidate()
        calibrationTimer = nil

        let activeSegment = sessionStartTime.map { max(0.0, Date().timeIntervalSince($0)) } ?? 0.0
        let totalDuration = priorSegmentDurationSeconds + activeSegment
        let record = LoggedSessionRecord(
            durationSeconds: totalDuration,
            targetBeatHz: currentConfig.targetBeatHz,
            carrierHz: currentConfig.carrierHz,
            recipeHash: currentConfig.computeRecipeHash(),
            completionStatus: completed ? "COMPLETED" : "INTERRUPTED",
            segmentResetCount: trajectoryResetCount
        )
        SessionLedgerStore.shared.appendRecord(record)
        sessionStartTime = nil
        priorSegmentDurationSeconds = 0.0
        trajectoryResetCount = 0
        setTelemetry { t in
            t.isPlaying = false
        }
    }

    public func runCalibrationTone() {
        conduit.update { p in
            p.isCalibrating = true
            p.calibrationLeftTone = true
        }
        calibrationTimer?.invalidate()
        calibrationTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
            self?.conduit.update { p in
                p.calibrationLeftTone = false
            }
            self?.calibrationTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
                self?.conduit.update { p in
                    p.isCalibrating = false
                }
            }
        }
    }

    private func startTrajectoryTracker() {
        setTelemetry { t in
            t.isPlaying = true
        }
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let start = self.sessionStartTime else { return }
            let elapsed = Date().timeIntervalSince(start)
            self.setTelemetry { t in
                t.sessionElapsedSeconds = elapsed
            }
            self.evaluateTrajectory(elapsedSeconds: elapsed)
        }
    }

    private func evaluateTrajectory(elapsedSeconds: Double) {
        let t_down = currentConfig.downshiftMinutes * 60.0
        let t_anchor = currentConfig.anchorMinutes * 60.0
        let t_rev = currentConfig.reverseMinutes * 60.0
        let totalDuration = currentConfig.totalDurationMinutes * 60.0

        var sleepMultiplier: Float = 1.0
        let remaining = totalDuration - elapsedSeconds
        if remaining <= 90.0 && remaining > 0.0 {
            sleepMultiplier = Float(remaining / 90.0)
        } else if remaining <= 0.0 {
            stop(completed: true)
            return
        }

        var beat: Double = currentConfig.targetBeatHz
        var breathBpm: Double = currentConfig.breathPaceBpm
        var spectralBrightening: Float = 0.0

        switch currentConfig.mode {
        case .downshiftReverse:
            if elapsedSeconds < t_down {
                let u = elapsedSeconds / t_down
                let s = u * u * (3.0 - 2.0 * u)
                beat = currentConfig.startBeatHz + (currentConfig.targetBeatHz - currentConfig.startBeatHz) * s
            } else if elapsedSeconds < (t_down + t_anchor) {
                beat = currentConfig.targetBeatHz
            } else {
                let u = (elapsedSeconds - t_down - t_anchor) / t_rev
                let s = u * u * (3.0 - 2.0 * u)
                beat = currentConfig.targetBeatHz + (currentConfig.reverseBeatHz - currentConfig.targetBeatHz) * s
                breathBpm = currentConfig.breathPaceBpm + (7.5 - currentConfig.breathPaceBpm) * s
                spectralBrightening = Float(s)
            }
        case .downshiftOnly:
            if elapsedSeconds < t_down {
                let u = elapsedSeconds / t_down
                let s = u * u * (3.0 - 2.0 * u)
                beat = currentConfig.startBeatHz + (currentConfig.targetBeatHz - currentConfig.startBeatHz) * s
            } else {
                beat = currentConfig.targetBeatHz
            }
        case .reverseOnly:
            if elapsedSeconds < t_anchor {
                beat = currentConfig.targetBeatHz
            } else {
                let u = (elapsedSeconds - t_anchor) / t_rev
                let s = u * u * (3.0 - 2.0 * u)
                beat = currentConfig.targetBeatHz + (currentConfig.reverseBeatHz - currentConfig.targetBeatHz) * s
                breathBpm = currentConfig.breathPaceBpm + (7.5 - currentConfig.breathPaceBpm) * s
                spectralBrightening = Float(s)
            }
        }

        conduit.update { p in
            p.currentBeatHz = beat
            p.breathPaceHz = breathBpm / 60.0
            p.sleepTaperMultiplier = sleepMultiplier
            p.droneSpectralBrightening = spectralBrightening
        }
    }
}
