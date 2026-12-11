# Steel Hardening & Recovery (pin-forge-prism)

- **Boundary Rule:** Do not overwrite validated `PRISM` artifact contracts or `SHA-256` checksum manifests without regenerating and verifying hashes.
- **Recovery Steps:**
  1. Check `git diff skills/pin-forge-prism/` and `dist/skills/`.
  2. Restore `skills/pin-forge-prism/` via `git checkout -- skills/pin-forge-prism/` if needed.
  3. Rebuild `dist/skills/pin-forge-prism.zip`.
