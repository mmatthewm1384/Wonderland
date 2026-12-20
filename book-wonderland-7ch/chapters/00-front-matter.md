# Colophon, Epistemic Key & AURA Legend

> Edition Target: 6" × 9" monograph · 151–199 pages (~176p nominal, ~47,100 words, 22 SVGs)  
> Baseline Lock: `main` pinned at `silent-silicon-v1.0.0-r2` (`69d6587b3`); worktree `/private/tmp/wonderland-7ch-rebuild` (`chore/ch02-supersede-0.1.2`)

## Front-Matter Scope & Budget (~1,600 Words)
<!-- Diagram: ../assets/diagrams/fig-00-aura-tokens.svg -->

This edition documents Wonderland as a reproducible engineering system rather than a folklore archive. Every claim in Chapters 1–7 is bound to an explicit epistemic marker so narrative wit never obscures what is actually verified on disk or across a socket.

### Epistemic Key
| Tag | Definition | Proof Required |
|---|---|---|
| `KNOWN` | Directly observed and reproducible on disk or in a verified build | Command output, SHA-256 digest, or committed artifact path |
| `INFERRED` | Logically derived from `KNOWN` constraints or system invariants | Explicit premise chain; never promoted without a test |
| `PROPOSED` | Intended schema, workflow, or gate not yet executed in release | Scoped design note or pending branch/PR |
| `UNKNOWN` | Unmeasured, absent, or blocked by missing runtime/socket state | Explicit blocker note; never guessed or backfilled with zeros |

### AURA Surface & Focal Tokens
- **Obsidian Canvas:** `#05070A` with print matte cream `#F5F0E6` for 6" × 9" interior stock.
- **Focal Accent:** `#B00040` (Crimson) paired with ATLAS Cyan `#00F0FF`, Marginalia Violet `#AA00FF`, and Crystal Emerald `#00FF66`.

### Open Release Gates (Pre-Release Checklist 0.1.4)
- **Unchecked items:** `#7` (live `virtio-vsock` RTT), `#9` (Crystal round-trip `receipt.json` schema), `#12` (multi-node private sync), `#13` (clean EPUB/PDF press with zero missing assets), and `#14` (`book-wonderland-7ch/exports/SHA256SUMS` absent in worktree).
- **Pinned `UNKNOWN` probes:** `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms`.
