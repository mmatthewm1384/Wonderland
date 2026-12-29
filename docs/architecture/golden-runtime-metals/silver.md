# Silver Tier — `#stop` Checkpoints

- **Status:** CHECKPOINT LEDGER
- **Scope:** Point-in-time snapshots recorded at `#stop` boundaries.

## Latest Snapshot (`2026-12-27`, `main` @ `c53a15d`)
- **Verified Image Tag & Digest:** `UNKNOWN` — `images/golden-debian/` is currently empty and `SHA256SUMS` is unseeded (`[INFO] no SHA256SUMS ... (UNKNOWN/unseeded)`).
- **CLI & Validator State:** `KNOWN` — `cli/wl.zsh check` passes (`zsh -n` clean, all 13 Option C directories present) and `cli/py/validate_layout.py` reports `ok=True docs=5 missing=0`.
- **Runtime & CAS Ledger:** `INFERRED` / drift noted — `guest/wl-vsock-agent` exists in the repo, while `crates/wonderland-spark` (`vfkit`/`gvproxy` backend) is currently unscaffolded (`crates/` is empty); `PROPOSED` cutovers and CAS ledger diffs must be separated from executed checks.
- **Rollback & Quarantine Drill:** `UNKNOWN` — no fresh rollback or quarantine archive run logged in this checkpoint; prior `wbackup` / `.pre-restore` paths remain operator-verified on demand.
