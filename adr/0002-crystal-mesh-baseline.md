# ADR-0002: Crystal Mesh Transport, Zone Boundaries, and Path Normalization

- **Owner:** Matthew Mahaney
- **Status:** PROPOSED
- **Date:** 2026-12-27
- **Lane:** [PIN] Wonderland — Crystal Mesh
- **Provenance:** Prior baseline commits `bb7b5f5` through `840fefe`, `e29a07b`, `dce121c`, `311f5ef`, `a07f58e`; audited workspace `HEAD` `daf1670` (checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Epistemic Tag:** `PROPOSED` (directory layout and starter zone manifest `KNOWN` at `main` @ `840fefe`; audited workspace `HEAD` `daf1670`; live peer keys and failover drills `UNKNOWN`)

## Context
`/Users/wonderland/Wonderland` already includes `mesh/wireguard/`, `mesh/zones/personal.json`, and the four-metal reference docs under `docs/architecture/crystal-mesh-metals/`. Without an explicit baseline decision, peer-to-peer transport, cross-zone access rules, and cross-OS filename normalization risk drifting between macOS and Linux nodes.

## Decision
1. **Transport Baseline:** Standardize peer-to-peer mesh transport on WireGuard (`mesh/wireguard/`) with explicit cert/key rotation. Keep legacy tunnel dependencies isolated or deprecated outside the canonical mesh path.
2. **Zone Isolation:** Enforce default-deny access boundaries via schema-validated JSON manifests under `mesh/zones/` (starting with `mesh/zones/personal.json`, `schema_version: "1.0"`, `zone_id: "personal-core"`). Disallow implicit cross-zone reads and writes.
3. **Path Normalization:** Normalize synced paths to `posix-nfc` across macOS and Linux nodes before persisting `Crystal` or `Gem` metadata or triggering sync reconciliation.
4. **Epistemic Tagging:** Label every peer key, CIDR allocation, endpoint discovery rule, and failover verification status as `KNOWN`, `INFERRED`, `PROPOSED`, or `UNKNOWN`.

## Alternatives Considered
- **Implicit cross-zone sync:** Rejected because it violates `Veil` isolation boundaries and makes auditability across zones brittle.
- **Unnormalized cross-OS paths:** Rejected due to macOS NFD vs. Linux NFC filename collisions during sync.
- **Unpinned legacy tunnel defaults:** Rejected to keep mesh transport deterministic and auditable under `mesh/wireguard/`.

## Blast Radius
- Affects `mesh/wireguard/`, `mesh/zones/`, `docs/architecture/crystal-mesh-metals/`, and future `Crystal Mesh` sync/peer tooling.
- Does not modify existing live host network interfaces or `main` commits (`bb7b5f5` through `840fefe`) until explicitly implemented and verified.

## Verification
- Run `python3 -m json.tool mesh/zones/personal.json > /dev/null` and `/Users/wonderland/Wonderland/cli/wl.zsh check`.
- Confirm zero `ERROR` or `WARN` findings in `validate_layout.py`.
- Replace `"wireguard_pubkey": "UNKNOWN"` in `mesh/zones/personal.json` only after generating and verifying real peer keys.

## Rollback
- Remove `adr/0002-crystal-mesh-baseline.md` if rejected; if already committed, `git revert <commit-sha>`.
- Keep any future WireGuard peer interface changes isolated behind backup configs before cutover.

## Verification Evidence
- **Status Gate:** `PROPOSED` (do not promote to `ACCEPTED` until peer-key, zone-boundary, `posix-nfc`, and failover checks are `PASS`)
- **Audited `HEAD`:** `bf26d6b` (historical checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Scope:** `mesh/wireguard/`, `mesh/zones/personal.json`, cross-OS `posix-nfc` normalization, failover drills
- **Peer Keys:** `UNKNOWN` | **Zone Boundaries:** `PASS` | **posix-nfc:** `UNKNOWN` | **Failover Drill:** `UNKNOWN` (`checked_at=2026-12-29T18:11:58Z`)
