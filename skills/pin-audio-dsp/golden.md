# Golden Baseline (pin-audio-dsp)

- **KNOWN:** Wonderland audio and DSP work covers EBU R128 (`-16 LUFS`) loudness normalization (`aura-dl`), `7.83 Hz` Schumann resonance binaural entrainment, vibro-acoustic FSK/formant channels, and indoor/outdoor acoustic damping and smoothing tools.
- **KNOWN:** `AuraPlayer` (`Sources/Audio/AuraDSPAndSoundboard.swift`) includes safe pad trigger/bank selection (`triggerPadSafe`, `selectPadBank`, `buildPresetBuffer`) verified on iPhone 16 Pro.
- **UNKNOWN:** Current DSP filter parameter presets in `apps/aura-player` and local HTML suites until inspected directly.
