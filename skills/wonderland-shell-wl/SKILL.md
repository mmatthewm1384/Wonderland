---
name: wonderland-shell-wl
description: Unified Zsh architecture, #pin channel alignment, and on-demand wl CLI helpers for Wonderland on Apple Silicon macOS.
license: Proprietary
metadata:
  owner: wonderland
  scope: pin-lane
  tiers: "golden,silver,bronze,steel"
---

# wonderland-shell-wl

Governs ~/.zshrc modular layout, #pin channel bindings, and synchronous wl CLI workflows (aura-dl.zsh, rclone staging, vfkit launchers) without background daemons.

## Four-Metal State Files

- [golden.md](golden.md) — Locked baseline contracts, verified digests, and ADR-approved rules (`#gold`).
- [silver.md](silver.md) — Active branch integration and tested candidates (`#silver`).
- [bronze.md](bronze.md) — Exploratory scratch notes and `#spec` drafts pruned on `#stop` (`#bronze`).
- [steel.md](steel.md) — Hardening, `Veil` isolation boundaries, secret hygiene, and rollback steps (`#steel`).
