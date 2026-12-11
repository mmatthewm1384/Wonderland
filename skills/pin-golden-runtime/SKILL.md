---
name: pin-golden-runtime
description: Four-metal lane skill for [PIN] Wonderland — Golden & Runtime (golden.md, silver.md, bronze.md, steel.md).
license: Proprietary
metadata:
  owner: wonderland
  scope: pin-lane
  tiers: "golden,silver,bronze,steel"
---

# pin-golden-runtime

Governs Debian Slim golden images (wonderland/golden-debian:0.1.2), SHA-256/BLAKE3 digests, drift checks, and runtime lifecycle gates.

## Four-Metal State Files

- [golden.md](golden.md) — Locked baseline contracts, verified digests, and ADR-approved rules (`#gold`).
- [silver.md](silver.md) — Active branch integration and tested candidates (`#silver`).
- [bronze.md](bronze.md) — Exploratory scratch notes and `#spec` drafts pruned on `#stop` (`#bronze`).
- [steel.md](steel.md) — Hardening, `Veil` isolation boundaries, secret hygiene, and rollback steps (`#steel`).
