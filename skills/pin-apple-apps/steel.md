# Steel Hardening & Recovery (pin-apple-apps)

- **Boundary Rule:** Keep Apple Developer signing secrets and `.mobileconfig` credentials in macOS Keychain—never in source files or uncommitted logs.
- **Recovery Steps:**
  1. Inspect `git diff skills/pin-apple-apps/` and `apps/aura-player/` status.
  2. Restore `skills/pin-apple-apps/` via `git checkout -- skills/pin-apple-apps/` if needed.
  3. Rebuild `dist/skills/pin-apple-apps.zip`.
