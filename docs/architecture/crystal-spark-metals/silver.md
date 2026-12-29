# Silver Tier — Crystal & Spark `#stop` Checkpoints

- **Status:** CHECKPOINT LEDGER
- **Scope:** Point-in-time snapshots of `Crystal` ↔ `Spark` boundary health and verification runs.

## Latest Snapshot (`2026-12-27`, `main`)
- **Workspace Layout:** `INFERRED` / drift noted — `guest/wl-vsock-agent/` and `images/golden-debian/` pass `cli/wl.zsh check`, while `crates/` is currently empty (`wonderland-spark` unscaffolded).
- **Guest Image Digest:** `UNKNOWN` — `images/golden-debian/SHA256SUMS` remains unseeded until a local Debian Slim `.img` artifact is staged.
- **Live `vsock` Handoff Test:** `UNKNOWN` — no end-to-end `Crystal` ↔ `Spark` payload round-trip executed in this session.

## `virtio-vsock` Verification Run (`PROPOSED` / Partial Evidence)

- **Run ID / Timestamp:** `UNKNOWN` (UTC ISO-8601)
- **Host / Guest Baseline:** `main` @ `df2cc00`; guest `guest/wl-vsock-agent` (`MAX_LINE_BYTES = 65536`, `AF_VSOCK` port `1024`); host `wonderland-spark` (`INFERRED` — unscaffolded / harness-only)
- **Round-Trip Latency (`AF_VSOCK:1024`, N = `UNKNOWN` trials):**
  - `p50`: `UNKNOWN` ms
  - `p95`: `UNKNOWN` ms
  - `p99`: `UNKNOWN` ms
  - `max`: `UNKNOWN` ms
- **Framing & Rejection Checks:**
  - Valid newline-delimited JSON envelope (`<= 65536` bytes): `UNKNOWN` (`PASS` / `FAIL`)
  - Oversized frame (`> 65536` bytes) rejected with `"frame exceeds 64 KiB cap"` and clean disconnect: `UNKNOWN` (`PASS` / `FAIL`)
  - Timeout clamp (`timeout_ms > 60000` bounded to `60s`): `UNKNOWN` (`PASS` / `FAIL`)
- **FD & Process Cleanup (Post-Teardown):**
  - Open `vsock` / `AF_VSOCK` FDs on host & guest: `0` (idle pre-run check via `pgrep` + `lsof -p` excluding PID `1024`; re-verify post-teardown)
  - Leaked `try_clone_writer()` / `BufReader` descriptors: `UNKNOWN` (target: `0`)
  - Orphaned `vfkit` / `gvproxy` / `wl-vsock-agent` processes: `0` (`no active vsock/vm processes`)
- **Artifact & Ledger Parity:**
  - `cli/wl.zsh check`: `PASS` (`main` @ `f71950c`, `validate_layout.py` `ok=True docs=40 missing=0 shown=0`, golden images `OK`)
  - `images/golden-debian/SHA256SUMS` vs. `/Volumes/T7_VAULT_HOT/wonderland-seed-v1/golden`: `UNKNOWN` (re-verify in same run)
- **Operator Sign-Off:** `PROPOSED` (blocked from `ACCEPTED` until live handoff metrics and `SHA256SUMS` parity are recorded)
