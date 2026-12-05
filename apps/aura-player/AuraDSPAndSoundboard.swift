import Foundation
import AVFoundation
import Combine
import SwiftUI

/// Defines spatial EQ curve configurations for AuraPlayer.
public enum EQPreset: String, CaseIterable, Identifiable, Sendable {
    case flat = "Flat"
    case bassBoost = "Bass Boost"
    case vocalPresence = "Vocal Presence"
    case lateNight = "Late Night"
    case auraWarmth = "AURA Warmth"

    public var id: String { rawValue }

    public var gains: [Float] {
        switch self {
        case .flat:
            return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        case .bassBoost:
            return [6.0, 5.5, 4.0, 2.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        case .vocalPresence:
            return [-2.0, -1.0, 0.0, 1.0, 3.0, 4.5, 3.5, 1.5, 0.0, -1.0]
        case .lateNight:
            return [-4.0, -2.0, 0.0, 0.0, 1.0, 1.5, 1.0, 0.0, -2.0, -5.0]
        case .auraWarmth:
            return [3.0, 3.5, 2.0, 1.0, 0.0, -1.0, -0.5, 1.0, 2.5, 4.0]
        }
    }
}

/// Metadata structure for a single trigger pad.
public struct SoundboardPad: Identifiable, Sendable {
    public let id: Int
    public var name: String
    public var fileURL: URL?
    public var isRecording: Bool
    public var isPlaying: Bool

    public init(id: Int, name: String, fileURL: URL? = nil, isRecording: Bool = false, isPlaying: Bool = false) {
        self.id = id
        self.name = name
        self.fileURL = fileURL
        self.isRecording = isRecording
        self.isPlaying = isPlaying
    }
}

/// Dynamic Audio Engine managing polyphonic trigger pads, continuous playback, 10-Band EQ, and direct sampling.
@MainActor
public final class AuraAudioEngine: ObservableObject {
    // Shared Engine Instances
    private let audioEngine = AVAudioEngine()
    private let mainPlayerNode = AVAudioPlayerNode()
    private let timePitchNode = AVAudioUnitTimePitch()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 10)
    private let soundboardMixer = AVAudioMixerNode()

    // 16 Polyphonic Soundboard Voice Nodes
    private var padNodes: [AVAudioPlayerNode] = []
    private var padAudioFiles: [Int: AVAudioFile] = [:]

    // ISO Standard Frequencies (Hz)
    public let eqFrequencies: [Float] = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]

    // Published State Models
    @Published public var pads: [SoundboardPad] = []
    @Published public var currentPreset: EQPreset = .flat
    @Published public var eqGains: [Float] = Array(repeating: 0.0, count: 10)
    @Published public var playbackRate: Float = 1.0 {
        didSet { timePitchNode.rate = playbackRate }
    }
    @Published public var pitchShiftCents: Float = 0.0 {
        didSet { timePitchNode.pitch = pitchShiftCents }
    }
    @Published public var audioDelayOffsetMs: Double = 0.0
    @Published public var activeRecordingPadID: Int? = nil

    // Recording Session State
    private var activeAudioRecorder: AVAudioFile?
    private let soundboardDirectory: URL

    public init() {
        // Setup Soundboard Directory in Documents Path
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.soundboardDirectory = docs.appendingPathComponent("Soundboard", isDirectory: true)
        try? FileManager.default.createDirectory(at: soundboardDirectory, withIntermediateDirectories: true)

        // Initialize 16 Pads
        self.pads = (0..<16).map { idx in
            let setPrefix = idx < 8 ? "Set A" : "Set B"
            let padOffset = idx < 8 ? idx + 1 : idx - 7
            return SoundboardPad(id: idx, name: "\(setPrefix) - Pad \(padOffset)")
        }

        setupAudioEngine()
        synthesizeDefaultPresets()
        configureEQBands()
    }

    private func setupAudioEngine() {
        // Attach Primary Track Components
        audioEngine.attach(mainPlayerNode)
        audioEngine.attach(timePitchNode)
        audioEngine.attach(eqNode)
        audioEngine.attach(soundboardMixer)

        // Connect Primary Processing Chain
        audioEngine.connect(mainPlayerNode, to: timePitchNode, format: nil)
        audioEngine.connect(timePitchNode, to: eqNode, format: nil)
        audioEngine.connect(eqNode, to: audioEngine.mainMixerNode, format: nil)

        // Attach and Connect 16 Polyphonic Soundboard Voice Nodes
        for idx in 0..<16 {
            let node = AVAudioPlayerNode()
            audioEngine.attach(node)
            audioEngine.connect(node, to: soundboardMixer, format: nil)
            padNodes.append(node)
        }

        // Connect Soundboard Sub-Mixer to Master Output
        audioEngine.connect(soundboardMixer, to: audioEngine.mainMixerNode, format: nil)

        do {
            try audioEngine.start()
        } catch {
            print("[AuraAudioEngine] Audio Engine Initialization Failed: \(error.localizedDescription)")
        }
    }

    private func configureEQBands() {
        for (index, frequency) in eqFrequencies.enumerated() {
            let band = eqNode.bands[index]
            band.frequency = frequency
            band.bandwidth = 1.0
            band.filterType = .parametric
            band.gain = 0.0
            band.bypass = false
        }
    }

    public func applyPreset(_ preset: EQPreset) {
        self.currentPreset = preset
        let gains = preset.gains
        self.eqGains = gains
        for i in 0..<10 {
            eqNode.bands[i].gain = gains[i]
        }
    }

    public func updateGain(for bandIndex: Int, gain: Float) {
        guard bandIndex >= 0 && bandIndex < 10 else { return }
        eqGains[bandIndex] = gain
        eqNode.bands[bandIndex].gain = gain
    }

    // Direct Pad Triggering (Polyphonic Execution)
    public func triggerPad(id: Int) {
        guard id >= 0 && id < 16 else { return }

        // Trigger synthesized asset if no custom file exists
        let targetURL: URL
        if let customURL = pads[id].fileURL {
            targetURL = customURL
        } else {
            targetURL = soundboardDirectory.appendingPathComponent("synth_pad_\(id).caf")
        }

        do {
            let file = try AVAudioFile(forReading: targetURL)
            let node = padNodes[id]

            node.stop()
            node.scheduleFile(file, at: nil) { [weak self] in
                Task { @MainActor in
                    self?.pads[id].isPlaying = false
                }
            }
            node.play()
            pads[id].isPlaying = true
        } catch {
            print("[AuraAudioEngine] Pad Trigger Execution Failed: \(error)")
        }
    }

    // Direct Live Microphone Sampler to Documents/Soundboard/
    public func toggleMicrophoneRecording(for padID: Int) {
        guard padID >= 0 && padID < 16 else { return }

        if pads[padID].isRecording {
            // Stop Current Recording
            audioEngine.inputNode.removeTap(onBus: 0)
            pads[padID].isRecording = false
            activeRecordingPadID = nil
            activeAudioRecorder = nil
            
            // Assign Target Captured File
            let capturedURL = soundboardDirectory.appendingPathComponent("mic_pad_\(padID).caf")
            pads[padID].fileURL = capturedURL
            pads[padID].name = "Rec Pad \(padID + 1)"
        } else {
            // Cancel active recording operations on other pads
            if let activeID = activeRecordingPadID {
                toggleMicrophoneRecording(for: activeID)
            }

            let outputURL = soundboardDirectory.appendingPathComponent("mic_pad_\(padID).caf")
            let inputNode = audioEngine.inputNode
            let inputFormat = inputNode.outputFormat(forBus: 0)

            do {
                let recorder = try AVAudioFile(forWriting: outputURL, settings: inputFormat.settings)
                self.activeAudioRecorder = recorder

                inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
                    try? recorder.write(from: buffer)
                }

                pads[padID].isRecording = true
                activeRecordingPadID = padID
            } catch {
                print("[AuraAudioEngine] Microphone Recording Setup Failed: \(error)")
            }
        }
    }

    // Generate Default Soundboard Assets for Initial Run
    private func synthesizeDefaultPresets() {
        let sampleRate: Double = 44100.0
        let duration = 0.25
        let totalFrames = AVAudioFrameCount(sampleRate * duration)

        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        for id in 0..<16 {
            let fileURL = soundboardDirectory.appendingPathComponent("synth_pad_\(id).caf")
            if FileManager.default.fileExists(atPath: fileURL.path) { continue }

            let frequency = 150.0 + (Double(id) * 40.0) // Dynamic pitched tone layout
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames) else { continue }
            buffer.frameLength = totalFrames

            let channels = buffer.floatChannelData?[0]
            for frame in 0..<Int(totalFrames) {
                let time = Double(frame) / sampleRate
                let value = sin(2.0 * .pi * frequency * time) * exp(-time * 8.0) // Percussive decay
                channels?[frame] = Float(value)
            }

            do {
                let audioFile = try AVAudioFile(forWriting: fileURL, settings: format.settings)
                try audioFile.write(from: buffer)
            } catch {
                print("[AuraAudioEngine] Failed to write synthesized pad asset: \(error)")
            }
        }
    }
}
