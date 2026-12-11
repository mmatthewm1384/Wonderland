# Golden Baseline (pin-apple-apps)

- **KNOWN:** Native iOS/macOS targets in Swift 6 and Xcode include `AuraPlayer` (`com.wonderland.AuraPlayer` in `apps/aura-player`), `AcousticVeil`, `Voice Capture`, `Schumann Drift`, and `BoundaryApp`, paired with local HTML tools (`sound-suite.html`, `providence.html`, `governance-digest.html`, `Synapse`).
- **KNOWN:** `AuraPlayer` was built, installed, and launched on iPhone 16 Pro via `xcrun devicectl device process launch --console`, verifying `Sources/Audio/AuraDSPAndSoundboard.swift` (`triggerPadSafe`, `selectPadBank`, `buildPresetBuffer`) with pad `id=2` fallback (`60000` frames) and playback (`55110` frames at `peakAmp=0.7494198`).
- **UNKNOWN:** Current Xcode build state and signing identity status in the active working tree.
