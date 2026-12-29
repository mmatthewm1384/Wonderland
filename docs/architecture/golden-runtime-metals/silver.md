# Silver Tier — `#stop` Checkpoints

- **Status:** CHECKPOINT LEDGER
- **Scope:** Point-in-time snapshots recorded at `#stop` boundaries.

## Latest Snapshot (`2026-12-29`, `main` @ `077091e`; prior `f71950c` check)
- **Verified Image Tag & Digest:** `INFERRED` / parity pending — `golden-debian-trixie-1.0.0.img`, `vmlinuz`, and `initrd.img` reported `OK` in the `f71950c` check; T7 parity vs. `/Volumes/T7_VAULT_HOT/wonderland-seed-v1/golden` awaits fresh re-verification (checkpoint `im_bb2f5c56794a6712` still pins `e29a07b`).
- **CLI & Validator State:** `KNOWN` — `cli/wl.zsh check` passed at `f71950c` (`zsh -n` clean, 14 directories + `.gitignore` OK) and `cli/py/validate_layout.py` reported `ok=True docs=40 missing=0 shown=0`.
- **Runtime & CAS Ledger:** `INFERRED` / drift noted — `guest/wl-vsock-agent` exists in the repo, while `crates/wonderland-spark` (`vfkit`/`gvproxy` backend) is currently unscaffolded (`crates/` is empty); `PROPOSED` cutovers and CAS ledger diffs must be separated from executed checks.
- **Rollback & Quarantine Drill:** `UNKNOWN` — no fresh rollback or quarantine archive run logged in this checkpoint; prior `wbackup` / `.pre-restore` paths remain operator-verified on demand.
