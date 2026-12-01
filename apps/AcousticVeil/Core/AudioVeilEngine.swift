import Foundation
import os
import AVFoundation
import Accelerate

struct CapturedAudioSegment {
    let samples: [Float]
    let sampleRate: Double
    let startedAt: Date
    let endedAt: Date
    let peakDBFS: Float
}

@MainActor
final class AudioVeilEngine: ObservableObject {
    @Published private(set) var isArmed = false
    @Published private(set) var isCapturing = false
    @Published var isTestSignalEnabled = false
    @Published var autoGateEnabled = true
    @Published var vadThresholdDB: Float = -38.0
    @Published var hangoverSeconds: Double = 1.2
    @Published var policy = AttenuationPolicy()

    @Published private(set) var peakDBFS: Float = -96.0
    @Published private(set) var rmsDBFS: Float = -96.0
    @Published private(set) var sampleRate: Double = 48000.0
    @Published private(set) var waveformSamples: [Float] = Array(repeating: 0, count: 128)
    @Published private(set) var statusMessage = "VEIL STANDBY — LOCAL ONLY"

    var onAudioBuffer: ((AVAudioPCMBuffer) -> Void)?
    var onCaptureSealed: ((CapturedAudioSegment) -> Void)?

    private let veilLogger = Logger(subsystem: "com.wonderland.AcousticVeil", category: "AudioVeilEngine")
    private let engine = AVAudioEngine()
    private let monitorMixer = AVAudioMixerNode()
    private let mixBus = AVAudioMixerNode()
    private var testSourceNode: AVAudioSourceNode?

    private var preRollBuffer: [Float] = []
    private var preRollCapacity: Int = 24000
    private var activeSamples: [Float] = []
    private var captureStartDate: Date?
    private var lastVoiceDate: Date = .distantPast
    private var capturePeakDB: Float = -96.0
    private var testPhase: Float = 0.0

    func arm() throws {
        guard !isArmed else { return }
        policy.resetForArm()

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker])
        try session.setActive(true, options: [])

        let inputNode = engine.inputNode
        let inOutFmt = inputNode.outputFormat(forBus: 0)
        let validInFmt: AVAudioFormat? = (inOutFmt.sampleRate > 0 && inOutFmt.channelCount > 0) ? inOutFmt : nil
        let effectiveRate = inOutFmt.sampleRate > 0 ? inOutFmt.sampleRate : (session.sampleRate > 0 ? session.sampleRate : 48000.0)

        sampleRate = effectiveRate
        preRollCapacity = max(1, Int(sampleRate * 0.5))
        preRollBuffer.removeAll(keepingCapacity: true)

        engine.stop()
        engine.reset()

        engine.attach(mixBus)
        engine.attach(monitorMixer)
        monitorMixer.outputVolume = 0.0

        engine.connect(engine.inputNode, to: mixBus, format: validInFmt)

        let mixOutFmt = mixBus.outputFormat(forBus: 0)
        let validMixFmt: AVAudioFormat? = (mixOutFmt.sampleRate > 0 && mixOutFmt.channelCount > 0) ? mixOutFmt : nil
        engine.connect(mixBus, to: monitorMixer, format: validMixFmt)

        mixBus.removeTap(onBus: 0)
        let tapFmt: AVAudioFormat? = validMixFmt ?? validInFmt
        mixBus.installTap(onBus: 0, bufferSize: 1024, format: tapFmt) { [weak self] buffer, _ in
            let frames = Int(buffer.frameLength)
            guard frames > 0, let channelData = buffer.floatChannelData else { return }
            let ch0 = channelData[0]
            let samples = Array(UnsafeBufferPointer(start: ch0, count: frames))
            guard let self else { return }
            Task { @MainActor in
                self.processSamples(samples)
            }
        }

        engine.prepare()
        try engine.start()
        isArmed = true
        statusMessage = "LOCAL VEIL ACTIVE — MONITOR MUTED"
    }

    private func processSamples(_ samples: [Float]) {
        guard isArmed, !samples.isEmpty else { return }
        var sumSq: Float = 0.0
        var peak: Float = 0.0
        for s in samples {
            let a = abs(s)
            if a > peak { peak = a }
            sumSq += s * s
        }
        let rms = sqrtf(sumSq / Float(samples.count))
        let dbFS = 20.0 * log10f(max(rms, 1e-7))
        let pkDB = 20.0 * log10f(max(peak, 1e-7))
        rmsDBFS = dbFS
        peakDBFS = max(peakDBFS, pkDB)
        if preRollCapacity > 0 {
            if samples.count >= preRollCapacity {
                preRollBuffer = Array(samples.suffix(preRollCapacity))
            } else {
                let overflow = (preRollBuffer.count + samples.count) - preRollCapacity
                if overflow > 0 {
                    preRollBuffer.removeFirst(min(overflow, preRollBuffer.count))
                }
                preRollBuffer.append(contentsOf: samples)
            }
        }
        if isCapturing {
            activeSamples.append(contentsOf: samples)
            capturePeakDB = max(capturePeakDB, pkDB)
            if autoGateEnabled && pkDB >= vadThresholdDB {
                lastVoiceDate = Date()
            } else if autoGateEnabled && Date().timeIntervalSince(lastVoiceDate) >= hangoverSeconds {
                sealCapture()
            }
        } else if autoGateEnabled && pkDB >= vadThresholdDB {
            lastVoiceDate = Date()
            capturePeakDB = pkDB
            captureStartDate = Date()
            activeSamples = preRollBuffer + samples
            isCapturing = true
        }
    }

    func disarm() {
        if isCapturing {
            sealCapture()
        }
        mixBus.removeTap(onBus: 0)
        engine.stop()
        engine.reset()
        testSourceNode = nil
        isArmed = false
        isTestSignalEnabled = false
        statusMessage = "VEIL STANDBY — LOCAL ONLY"
    }

    func applyAttenuationPolicy() {
        monitorMixer.outputVolume = policy.effectiveLiveMonitorVolume
    }

    func beginManualCapture() {
        guard isArmed, !isCapturing else { return }
        startCaptureWindow(at: Date(), initialPeak: peakDBFS)
    }

    func sealCapture() {
        guard isCapturing else { return }
        isCapturing = false
        let endedAt = Date()
        let startedAt = captureStartDate ?? endedAt
        let frames = activeSamples
        activeSamples.removeAll()
        captureStartDate = nil

        let duration = Double(frames.count) / sampleRate
        if duration >= 0.25 {
            let segment = CapturedAudioSegment(
                samples: frames,
                sampleRate: sampleRate,
                startedAt: startedAt,
                endedAt: endedAt,
                peakDBFS: capturePeakDB
            )
            onCaptureSealed?(segment)
        }
        statusMessage = isArmed ? "LOCAL VEIL ACTIVE — MONITOR MUTED" : "VEIL STANDBY — LOCAL ONLY"
    }

    private func startCaptureWindow(at timestamp: Date, initialPeak: Float) {
        isCapturing = true
        captureStartDate = timestamp
        lastVoiceDate = timestamp
        capturePeakDB = initialPeak
        activeSamples = preRollBuffer
        preRollBuffer.removeAll(keepingCapacity: true)
        statusMessage = "CAPTURING INCOMING VOICE..."
    }

    private func handleTap(_ buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return }

        let samples = Array(UnsafeBufferPointer(start: channel, count: frameCount))
        var rms: Float = 0.0
        var peak: Float = 0.0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(frameCount))
        vDSP_maxmgv(samples, 1, &peak, vDSP_Length(frameCount))

        let peakDB = max(-96.0, 20.0 * log10f(max(peak, 1e-6)))
        let rmsDB = max(-96.0, 20.0 * log10f(max(rms, 1e-6)))

        let strideStep = max(1, frameCount / 128)
        var wave = [Float](repeating: 0, count: 128)
        for i in 0..<128 {
            wave[i] = samples[min(frameCount - 1, i * strideStep)]
        }

        onAudioBuffer?(buffer)

        Task { @MainActor in
            self.peakDBFS = peakDB
            self.rmsDBFS = rmsDB
            self.waveformSamples = wave

            let now = Date()
            if self.isCapturing {
                self.activeSamples.append(contentsOf: samples)
                self.capturePeakDB = max(self.capturePeakDB, peakDB)
                if peakDB >= self.vadThresholdDB {
                    self.lastVoiceDate = now
                } else if self.autoGateEnabled && now.timeIntervalSince(self.lastVoiceDate) >= self.hangoverSeconds {
                    self.sealCapture()
                }
            } else {
                self.preRollBuffer.append(contentsOf: samples)
                if self.preRollBuffer.count > self.preRollCapacity {
                    self.preRollBuffer.removeFirst(self.preRollBuffer.count - self.preRollCapacity)
                }
                if self.autoGateEnabled && peakDB >= self.vadThresholdDB {
                    self.startCaptureWindow(at: now, initialPeak: peakDB)
                }
            }
        }
    }
}
