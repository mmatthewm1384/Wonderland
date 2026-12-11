# Steel Hardening & Recovery (pin-golden-runtime)

- **Boundary Rule:** Never promote an unverified image digest to `golden.md` as certified; distinguish `KNOWN` local test skips from full image verification.
- **Recovery Steps:**
  1. Check `git diff skills/pin-golden-runtime/` and verify `SHA-256` digests before trusting any image tag.
  2. Roll back lane edits with `git checkout -- skills/pin-golden-runtime/` if needed.
  3. Rebuild `dist/skills/pin-golden-runtime.zip`.
