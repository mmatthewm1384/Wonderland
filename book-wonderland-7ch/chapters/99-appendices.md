# Appendices: CLI Reference, Schema Index & Probe Ledger

> Epistemic Anchor: `KNOWN` for `cli/wl.zsh` dispatch structure and worktree paths; `UNKNOWN` for uncaptured guest transport timings.

## Appendix A — `wl book` Subcommand Reference (~600 Words)
<!-- Diagram: ../assets/diagrams/fig-99-release-ledger.svg -->

- `wl book synthesize`: Generates AURA SVG diagrams and checks `MANIFEST.sha256`.
- `wl book audit`: Runs diagram determinism checks, stale `0.1.2`/`0.1.3` sweeps, `audit_book_budget.py`, and `wl-forge-core` unit tests.
- `wl book stage`: Copies chapter markdown and diagram assets into `.staging/wonderland-7ch`.
- `wl book forge`: Builds `tools/rust/wl-forge-core`.
- `wl book press`: Compiles `wonderland-7ch.epub` and `wonderland-7ch.pdf`, enforcing the `pdfinfo` `151–199p` gate.
- `wl book bundle`: Computes and verifies `book-wonderland-7ch/exports/SHA256SUMS`.
- `wl book receipt`: Emits and verifies `release-receipt.json` using a path relative to `$wt`.

## Appendix B — Receipt & Worktree Invariants (~600 Words)
- Keep `main` unmutated and keep `/private/tmp/wonderland-7ch-rebuild` isolated.
- Keep `/private/tmp/wonderland-rebuild` isolated from `/private/tmp/wonderland-7ch-rebuild`.
- Verify `golden-debian-trixie-0.1.4.img` (`1a77f249432aecda9317e152f463333c7c67dd4fc9de34e5da529f6434bb6efe`) before trusting seed-derived claims. (KNOWN digest)

## Appendix C — Open Probe Ledger & Promotion Rules (~600 Words)
| Metric / Gate | Current Status | Blocker / Artifact Needed |
|---|---|---|
| `virtio_vsock_active_rtt` | `UNKNOWN` | Live `sparks/*/run/vsock-agent.sock` capture |
| `nerdctl_probe_ms` | `UNKNOWN` | Guest container runtime probe output |
| `virtio_fs_guest_rtt_ms` | `UNKNOWN` | Guest-side virtio-fs timing receipt |
| Checklist #14 (`SHA256SUMS`) | `OPEN` | Materialized `book-wonderland-7ch/exports/SHA256SUMS` |
