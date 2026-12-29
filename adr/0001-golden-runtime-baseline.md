# ADR-0001: Spark Golden Image & Host Runtime Baseline

- **Owner:** Matthew Mahaney
- **Status:** PROPOSED
- **Date:** 2026-12-27
- **Lane:** [PIN] Wonderland — Golden & Runtime
- **Provenance:** Prior baseline commits `bb7b5f5`, `e281a6e`, `e29a07b`, `dce121c`; audited workspace `HEAD` `8f3819e` (checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Epistemic Tag:** `PROPOSED` (invariants `KNOWN` at `8f3819e`; fresh T7 `SHA256SUMS` parity recording pending)

## Context
`/Users/wonderland/Wonderland` is organized around local-first engineering on Apple M4 macOS with `Spark` micro-VMs, `cli/wl.zsh`, `cli/py/validate_layout.py`, and four-metal lane docs (`golden.md`, `silver.md`, `bronze.md`, `steel.md`). Earlier ad-hoc setups risked guest OS drift, unverified image promotion, and Zsh function shadowing.

## Decision
1. **Guest OS:** Lock `Debian Slim` as the sole `Spark` guest OS baseline; prohibit non-Debian guest baselines in `Spark` / `golden-debian` docs and enforce this via `validate_layout.py` (`BANNED_TERM_UBUNTU_IN_SPARK_DOC`).
2. **Integrity Gate:** Require `SHA256SUMS` verification under `images/golden-debian/` prior to image promotion.
3. **Runtime Boundaries:** Enforce ephemeral scratch cleanup, explicit `vfkit` stdio/TTY and `virtio-vsock` framing boundaries, and zero host-daemon leakage.
4. **Shell & Terminal:** Keep `wcopy`, `wbackup`, `wrestore`, and `_wcopy` in `~/.config/zsh/wonderland-helpers.zsh` (no shadowing definitions in `~/.zshrc`), and use Ghostty with `AURA` (`#0A0A0D` / `#B00040`) plus `Ctrl+Space` quick-terminal toggle.

## Alternatives Considered
- **Non-Debian guest images for Spark:** Rejected to prevent baseline drift and keep `golden-debian` audits deterministic.
- **Unchecked image promotion:** Rejected due to supply-chain and rollback risk.
- **Keeping `wcopy` inline in `~/.zshrc`:** Rejected after confirming function shadowing against `wonderland-helpers.zsh`.

## Blast Radius
- Affects `Spark` image promotion workflows, `cli/wl.zsh check`, `cli/py/validate_layout.py`, and new interactive Zsh sessions sourcing `~/.zshrc`.
- Does not alter existing `main` commits (`bb7b5f5`, `e281a6e`) until staged and committed.

## Verification
- Run `/Users/wonderland/Wonderland/cli/wl.zsh check` and `python3 -m py_compile /Users/wonderland/Wonderland/cli/py/validate_layout.py`.
- Confirm `SHA256SUMS` is generated and verified once golden image artifacts are placed in `images/golden-debian/`.

## Rollback
- Revert or remove `adr/0001-golden-runtime-baseline.md` if rejected; if already committed, `git revert <commit-sha>`.
- Restore prior shell/Ghostty configs from timestamped `~/.zshrc.bak.*` or `~/.config/ghostty/config.bak.*` backups if needed.

## Verification Evidence
- **Status Gate:** `PROPOSED` (do not promote to `ACCEPTED` until live parity is `PASS` with `fail=0` and `missing=0`)
- **Audited `HEAD`:** `a07f58e` (historical checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Manifest:** `images/golden-debian/SHA256SUMS`
- **Seed Target:** `/Volumes/T7_VAULT_HOT/wonderland-seed-v1/golden`
- **Parity State:** `PASS` (`ok=3`, `fail=0`, `missing=0`, `checked_at=2026-12-29T18:07:29Z`)
