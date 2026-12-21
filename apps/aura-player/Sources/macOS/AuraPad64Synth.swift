import AVFoundation
import Foundation

final class AuraPad64Synth: @unchecked Sendable {
    private struct Voice {
        var note: UInt8
        var phase: Double
        var phaseInc: Double
        var gain: Float
        var active: Bool
    }

    private final class VoiceState: @unchecked Sendable {
        let lock = NSLock()
        var voices: [Voice] = []
        let sampleRate: Double

        init(sampleRate: Double) {
            self.sampleRate = sampleRate
        }
    }

    private let engine = AVAudioEngine()
    private let sourceNode: AVAudioSourceNode
    private let state: VoiceState

    init() {
        let outputFormat = engine.outputNode.inputFormat(forBus: 0)
        let sr = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 48_000
        let voiceState = VoiceState(sampleRate: sr)
        self.state = voiceState

        let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        self.sourceNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let firstBuf = ablPointer.first,
                  let data = firstBuf.mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }

            voiceState.lock.lock()
            defer { voiceState.lock.unlock() }

            for frame in 0..<Int(frameCount) {
                var sample: Float = 0
                for i in voiceState.voices.indices where voiceState.voices[i].active {
                    let p = voiceState.voices[i].phase
                    let tri = Float(2.0 * abs(2.0 * (p - floor(p + 0.5))) - 1.0)
                    let sine = sinf(Float(p * 2.0 * .pi))
                    sample += (0.55 * tri + 0.45 * sine) * voiceState.voices[i].gain * 0.18
                    voiceState.voices[i].phase += voiceState.voices[i].phaseInc
                    if voiceState.voices[i].phase >= 1.0 {
                        voiceState.voices[i].phase -= 1.0
                    }
                    voiceState.voices[i].gain *= 0.99993
                    if voiceState.voices[i].gain < 0.0008 {
                        voiceState.voices[i].active = false
                    }
                }
                data[frame] = max(-0.95, min(0.95, sample))
            }
            return noErr
        }

        engine.attach(sourceNode)
        engine.connect(sourceNode, to: engine.mainMixerNode, fromBus: 0, toBus: 0, format: nil)
        engine.mainMixerNode.outputVolume = 0.75
        try? engine.start()
    }

    func noteOn(midiNote: UInt8, velocity: Float) {
        if !engine.isRunning {
            try? engine.start()
        }
        let freq = 440.0 * pow(2.0, (Double(midiNote) - 69.0) / 12.0)
        let inc = freq / state.sampleRate
        let clampedVel = max(0.05, min(1.0, velocity))

        state.lock.lock()
        defer { state.lock.unlock() }

        if let existing = state.voices.firstIndex(where: { $0.note == midiNote }) {
            state.voices[existing].phaseInc = inc
            state.voices[existing].gain = clampedVel
            state.voices[existing].active = true
            return
        }

        if state.voices.count < 16 {
            state.voices.append(Voice(note: midiNote, phase: 0, phaseInc: inc, gain: clampedVel, active: true))
        } else if let idx = state.voices.firstIndex(where: { !$0.active }) ?? state.voices.indices.first {
            state.voices[idx] = Voice(note: midiNote, phase: 0, phaseInc: inc, gain: clampedVel, active: true)
        }
    }

    func noteOff(midiNote: UInt8) {
        state.lock.lock()
        defer { state.lock.unlock() }
        for i in state.voices.indices where state.voices[i].note == midiNote {
            state.voices[i].gain *= 0.15
            if state.voices[i].gain < 0.01 {
                state.voices[i].active = false
            }
        }
    }
}
