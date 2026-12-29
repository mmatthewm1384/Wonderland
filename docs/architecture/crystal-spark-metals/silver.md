# Silver Tier — Crystal & Spark `#stop` Checkpoints

- **Status:** CHECKPOINT LEDGER
- **Scope:** Point-in-time snapshots of `Crystal` ↔ `Spark` boundary health and verification runs.

## Latest Snapshot (`2026-12-27`, `main`)
- **Workspace Layout:** `INFERRED` / drift noted — `guest/wl-vsock-agent/` and `images/golden-debian/` pass `cli/wl.zsh check`, while `crates/` is currently empty (`wonderland-spark` unscaffolded).
- **Guest Image Digest:** `UNKNOWN` — `images/golden-debian/SHA256SUMS` remains unseeded until a local Debian Slim `.img` artifact is staged.
- **Live `vsock` Handoff Test:** `UNKNOWN` — no end-to-end `Crystal` ↔ `Spark` payload round-trip executed in this session.
