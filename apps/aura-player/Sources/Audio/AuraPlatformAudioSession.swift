import Foundation
import AVFAudio

enum AuraPlatformAudioError: Error {
    case activationFailed(String)
}

@MainActor
enum AuraPlatformAudioSession {
    static func configurePlaybackAndRecording() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetoothA2DP, .mixWithOthers]
            )
            try session.setActive(true)
        } catch {
            throw AuraPlatformAudioError.activationFailed(error.localizedDescription)
        }
        #elseif os(macOS)
        // macOS AVAudioEngine binds directly to CoreAudio default output/input devices
        // without AVAudioSession activation.
        #endif
    }

    static func deactivateIfPossible() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        #endif
    }
}
