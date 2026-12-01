import Foundation
import AVFoundation
import Speech

@MainActor
final class SpeechGateCoordinator: ObservableObject {
    @Published private(set) var liveTranscript: String = ""
    @Published private(set) var isRecognizing: Bool = false

    private let recognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    init(locale: Locale = Locale(identifier: "en-US")) {
        self.recognizer = SFSpeechRecognizer(locale: locale)
    }

    func beginWindow() {
        endWindow()
        guard let recognizer, recognizer.isAvailable else {
            liveTranscript = ""
            isRecognizing = false
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        recognitionRequest = request
        liveTranscript = ""
        isRecognizing = true

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, _ in
            guard let self, let result else { return }
            let formatted = result.bestTranscription.formattedString
            Task { @MainActor in
                self.liveTranscript = formatted
            }
        }
    }

    func append(buffer: AVAudioPCMBuffer) {
        guard isRecognizing else { return }
        recognitionRequest?.append(buffer)
    }

    func endWindowAndConsumeTranscript() -> String {
        let captured = liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        isRecognizing = false
        liveTranscript = ""
        return captured.isEmpty ? "[No speech transcript captured]" : captured
    }

    func endWindow() {
        _ = endWindowAndConsumeTranscript()
    }
}
