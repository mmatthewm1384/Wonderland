import AVFoundation
import SwiftUI

enum AuraPadDiagnosticError: Error {
    case emptyOrNilBuffer
    case zeroRemainingFrames
    case bufferAllocationFailed
    case converterUnavailable
    case conversionFailed(AVAudioConverterOutputStatus)
}

/// Consolidated AVAudioSession, AVAudioEngine, format-matching, empty-pad,
/// route/interruption, and buffer safety helpers for AuraPlayer soundboard taps.
final class AuraPadSoundboardController {
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var isEngineConfigured = false
    private var sessionObservers: [NSObjectProtocol] = []

    init() {
        configureGraphIfNeeded()
        installSessionObservers()
    }

    deinit {
        for token in sessionObservers {
            NotificationCenter.default.removeObserver(token)
        }
    }

    func configureGraphIfNeeded() {
        guard !isEngineConfigured else { return }
        engine.attach(playerNode)
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)
        isEngineConfigured = true
    }

    func ensureSessionAndEngineReady() throws {
        configureGraphIfNeeded()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)

        if !engine.isRunning {
            engine.prepare()
            try engine.start()
        }
    }

    func loadAlignedBuffer(from url: URL) throws -> AVAudioPCMBuffer {
        let audioFile = try AVAudioFile(forReading: url)
        let sourceFormat = audioFile.processingFormat
        let remaining = max(AVAudioFramePosition(0), audioFile.length - audioFile.framePosition)

        guard remaining > 0 else {
            throw AuraPadDiagnosticError.zeroRemainingFrames
        }

        let maxCapacity = AVAudioFrameCount(min(remaining, AVAudioFramePosition(UInt32.max)))
        guard let readBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: maxCapacity) else {
            throw AuraPadDiagnosticError.bufferAllocationFailed
        }

        try audioFile.read(into: readBuffer)
        guard readBuffer.frameLength > 0 else {
            throw AuraPadDiagnosticError.emptyOrNilBuffer
        }

        try ensureSessionAndEngineReady()
        let mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        return try matchBuffer(readBuffer, to: mixerFormat)
    }

    func handlePadTap(
        index: Int,
        buffers: [AVAudioPCMBuffer?],
        onBeforeSchedule: ((AVAudioPCMBuffer) -> Void)? = nil
    ) {
        guard buffers.indices.contains(index) else {
            print("[AuraPadDiag] Pad index \(index) out of range (count: \(buffers.count))")
            return
        }

        guard let rawBuffer = buffers[index], rawBuffer.frameLength > 0 else {
            print("[AuraPadDiag] Pad index \(index) is nil or empty; skipping safely")
            return
        }

        do {
            try ensureSessionAndEngineReady()
            let mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)
            let aligned = try matchBuffer(rawBuffer, to: mixerFormat)
            onBeforeSchedule?(aligned)

            if !playerNode.isPlaying {
                playerNode.play()
            }
            playerNode.scheduleBuffer(aligned, completionHandler: nil)
        } catch {
            print("[AuraPadDiag] Pad index \(index) playback guard caught error: \(error)")
        }
    }

    func matchBuffer(_ buffer: AVAudioPCMBuffer, to targetFormat: AVAudioFormat) throws -> AVAudioPCMBuffer {
        guard buffer.frameLength > 0 else {
            throw AuraPadDiagnosticError.emptyOrNilBuffer
        }

        let src = buffer.format
        if src.sampleRate == targetFormat.sampleRate,
           src.channelCount == targetFormat.channelCount,
           src.commonFormat == targetFormat.commonFormat,
           src.isInterleaved == targetFormat.isInterleaved {
            return buffer
        }

        guard let converter = AVAudioConverter(from: src, to: targetFormat) else {
            throw AuraPadDiagnosticError.converterUnavailable
        }

        let ratio = targetFormat.sampleRate / src.sampleRate
        let capacity = AVAudioFrameCount(max(1, Int((Double(buffer.frameLength) * ratio).rounded(.up))))
        guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
            throw AuraPadDiagnosticError.bufferAllocationFailed
        }

        var conversionError: NSError?
        var inputProvided = false
        let status = converter.convert(to: converted, error: &conversionError) { _, outStatus in
            if inputProvided {
                outStatus.pointee = .noDataNow
                return nil
            }
            inputProvided = true
            outStatus.pointee = .haveDataFromInputStream
            return buffer
        }

        if let conversionError {
            throw conversionError
        }

        guard status != .error, converted.frameLength > 0 else {
            throw AuraPadDiagnosticError.conversionFailed(status)
        }

        return converted
    }

    private func installSessionObservers() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()

        let routeToken = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: nil
        ) { [weak self] notification in
            self?.handleRouteChange(notification: notification)
        }

        let interruptionToken = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: nil
        ) { [weak self] notification in
            self?.handleInterruption(notification: notification)
        }

        let resetToken = center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: session,
            queue: nil
        ) { [weak self] _ in
            self?.handleMediaServicesReset()
        }

        sessionObservers = [routeToken, interruptionToken, resetToken]
    }

    private func handleRouteChange(notification: Notification) {
        guard let info = notification.userInfo,
              let raw = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else {
            return
        }

        if reason == .oldDeviceUnavailable {
            playerNode.stop()
            print("[AuraPadDiag] Route changed (.oldDeviceUnavailable); stopped playerNode cleanly")
        } else {
            print("[AuraPadDiag] Route change reason: \(reason.rawValue)")
        }
    }

    private func handleInterruption(notification: Notification) {
        guard let info = notification.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else {
            return
        }

        switch type {
        case .began:
            playerNode.pause()
            print("[AuraPadDiag] Audio interruption began; paused playerNode")
        case .ended:
            let optsRaw = (info[AVAudioSessionInterruptionOptionKey] as? UInt) ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optsRaw)
            guard options.contains(.shouldResume) else { return }
            do {
                try AVAudioSession.sharedInstance().setActive(true)
                if !engine.isRunning {
                    engine.prepare()
                    try engine.start()
                }
                print("[AuraPadDiag] Audio interruption ended with .shouldResume; session/engine ready")
            } catch {
                print("[AuraPadDiag] Post-interruption recovery error: \(error)")
            }
        @unknown default:
            break
        }
    }

    private func handleMediaServicesReset() {
        engine.stop()
        isEngineConfigured = false
        configureGraphIfNeeded()
        print("[AuraPadDiag] Media services reset; rebuilt audio engine graph")
    }
}

struct SafeSoundboardPadButton: View {
    let index: Int
    let isPopulated: Bool
    let onTap: (Int) -> Void

    var body: some View {
        Button {
            guard isPopulated else {
                print("[AuraPadDiag] Ignored tap on unpopulated pad \(index)")
                return
            }
            onTap(index)
        } label: {
            Text("Pad \(index + 1)")
        }
        .disabled(!isPopulated)
    }
}
