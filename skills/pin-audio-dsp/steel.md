# Steel Hardening & Recovery (pin-audio-dsp)

- **Boundary Rule:** Enforce safe output gain and loudness targets (`-16 LUFS` reference) and avoid unverified extreme vibro-acoustic/haptic drive profiles.
- **Recovery Steps:**
  1. Inspect `git diff skills/pin-audio-dsp/`.
  2. Revert unintended changes with `git checkout -- skills/pin-audio-dsp/`.
  3. Rebuild `dist/skills/pin-audio-dsp.zip`.
