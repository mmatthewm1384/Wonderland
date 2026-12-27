# Golden Tier — Golden & Runtime Baseline

- **Status:** LOCKED / ENFORCED (baseline invariants `KNOWN`; digest verification pending)
- **Scope:** Canonical rules for `Spark` micro-VMs and `golden-debian` image promotion.

## Locked Rules
- **Guest OS Baseline:** `Debian Slim` (`debian:trixie-slim` / `arm64`) is the sole `Spark` guest OS baseline; non-Debian/Ubuntu guest baselines are prohibited in `Spark` and `golden-debian` documentation and enforced by `cli/py/validate_layout.py` (`BANNED_TERM_UBUNTU_IN_SPARK_DOC`).
- **Digest Integrity Gate:** Image promotion requires a verified `SHA256SUMS` manifest under `images/golden-debian/` matching the staged image artifacts.
- **Runtime & Isolation Boundaries:** Enforce ephemeral scratch cleanup, zero host-daemon leakage, and explicit `vfkit` stdio/TTY plus `virtio-vsock` (`AF_VSOCK` port `1024`) framing boundaries.
- **Epistemic Tagging:** Every baseline claim must carry an explicit status (`KNOWN`, `INFERRED`, `PROPOSED`, or `UNKNOWN`).
