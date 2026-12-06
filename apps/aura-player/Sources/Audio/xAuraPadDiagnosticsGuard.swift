#!/usr/bin/env python3
"""Safe Python injector for AuraPlayer diagnostics and triggerPadSafe brace/bounds fix."""

from __future__ import annotations

import argparse
import datetime
import re
import shutil
import subprocess
from pathlib import Path

APP_ROOT = Path("/Users/wonderland/Wonderland/apps/aura-player")
SOUNDBOARD_FILE = APP_ROOT / "Sources/Audio/AuraDSPAndSoundboard.swift"
GUARD_FILE = APP_ROOT / "AuraPadDiagnosticsGuard.swift"

GUARD_SWIFT_SOURCE = r"""import AVFoundation
import SwiftUI

enum AuraPadDiagnosticError: Error {
    case emptyOrNilBuffer
    case zeroRemainingFrames
    case bufferAllocationFailed
    case converterUnavailable
    case conversionFailed(AVAudioConverterOutputStatus)
}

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
    }
}
"""

TRIGGER_BLOCK_PATTERN = re.compile(
    r"public func triggerPadSafe\(_ id: Int, engine: AVAudioEngine\)\s*\{"
    r".*?"
    r"guard padPlayers\.indices\.contains\(id\), let rawBuffer = padBuffers\[id\], rawBuffer\.frameLength > 0 else \{\s*"
    r'logPadDiag\("guard return: missing or empty buffer id=\\\(id\)"\)\s*'
    r"return\s*\n\s*\}",
    re.DOTALL,
)

TRIGGER_GUARD_REPLACEMENT = r"""public func triggerPadSafe(_ id: Int, engine: AVAudioEngine) {
        attachSixteenPadPlayersIfNeeded(to: engine)
        while padPlayers.count < 16 {
            let p = AVAudioPlayerNode()
            padPlayers.append(p)
        }

        guard padPlayers.indices.contains(id),
              padBuffers.indices.contains(id),
              let rawBuffer = padBuffers[id],
              rawBuffer.frameLength > 0 else {
            logPadDiag("guard return: invalid index or missing or empty buffer id=\(id)")
            return
        }"""


def backup_file(path: Path) -> Path:
    stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    bak = path.with_name(f"{path.name}.{stamp}.bak")
    shutil.copy2(path, bak)
    return bak


def parse_check(path: Path) -> None:
    if shutil.which("swiftc") is None:
        print(f"[INFO] swiftc not found; skipped parse check for {path}")
        return
    res = subprocess.run(
        ["swiftc", "-parse", str(path)],
        capture_output=True,
        text=True,
        check=False,
    )
    if res.returncode == 0:
        print(f"[PASS] swiftc -parse ok: {path}")
    else:
        print(f"[WARN] swiftc -parse issues in {path}:\n{res.stderr.strip()}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Inject AuraPlayer guards safely.")
    parser.add_argument("--apply", action="store_true", help="Write changes with .bak backups")
    args = parser.parse_args()

    if not SOUNDBOARD_FILE.is_file():
        print(f"[ERROR] Missing file: {SOUNDBOARD_FILE}")
        return 1

    original = SOUNDBOARD_FILE.read_text(encoding="utf-8")
    patched, count = TRIGGER_BLOCK_PATTERN.subn(TRIGGER_GUARD_REPLACEMENT, original, count=1)

    if not args.apply:
        print("[DRY-RUN] No files modified.")
        print(f"  Soundboard file : {SOUNDBOARD_FILE} (triggerPadSafe pattern matches: {count})")
        print(f"  Guard helper file: {GUARD_FILE}")
        return 0

    bak_sb = backup_file(SOUNDBOARD_FILE)
    print(f"[BACKUP] {bak_sb}")
    if count > 0:
        SOUNDBOARD_FILE.write_text(patched, encoding="utf-8")
        print(f"[PATCHED] {SOUNDBOARD_FILE}")
    else:
        print(f"[SKIP] Pattern not matched in {SOUNDBOARD_FILE}; inspect manually before patching")
    parse_check(SOUNDBOARD_FILE)

    if GUARD_FILE.exists():
        bak_gf = backup_file(GUARD_FILE)
        print(f"[BACKUP] {bak_gf}")
    GUARD_FILE.write_text(GUARD_SWIFT_SOURCE.lstrip(), encoding="utf-8")
    print(f"[WROTE] {GUARD_FILE}")
    parse_check(GUARD_FILE)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
