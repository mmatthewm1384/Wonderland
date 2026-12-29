# ADR-0003: Crystal and Spark Alignment Baseline

- **Owner:** Matthew Mahaney
- **Status:** PROPOSED
- **Date:** 2026-12-27
- **Lane:** [PIN] Wonderland — Crystal & Spark Alignment
- **Requires:** ADR-0001 (guest OS + digest gate), ADR-0004 (PRISM schema & TTL contracts)
- **Provenance:** Prior baseline snapshot `main` @ `6719929`, `e29a07b`, `dce121c`, `311f5ef`, `49ef32d`, `bb6bec6`, `bf26d6b`; audited workspace `HEAD` `7933449` (checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Epistemic Tag:** `PROPOSED` (workspace layout and four-metal lane docs `KNOWN` at `49ef32d`; audited workspace `HEAD` `7933449`; live `virtio-vsock` port `1024` round-trips, FD teardown, and `SHA256SUMS` digests `UNKNOWN`)

## Context
`/Users/wonderland/Wonderland` establishes `Crystal` (durable memory and provenance) and `Spark` (isolated micro-VM compute on `Debian Slim` via `vfkit` and `guest/wl-vsock-agent`) alongside `docs/architecture/crystal-spark-metals/`. Without an explicit alignment ADR, guest workloads risk mutating durable state directly, leaking ephemeral scratch data, or bypassing provenance checks during artifact promotion.

## Decision
1. **Memory vs. Compute Separation:** `Crystal` owns durable records, schemas, and provenance; `Spark` executes isolated, ephemeral compute and never mutates durable `Crystal` stores in place.
2. **Framed `virtio-vsock` Handoff Boundaries:** Pass inputs to `Spark` via read-only mounts or framed `virtio-vsock` (`AF_VSOCK` port `1024`) envelopes with explicit size limits, timeouts, and checksum verification. Ephemeral scratch disks are discarded on shutdown with zero host-daemon leakage.
3. **Gem Promotion Gates:** Promote `Spark` outputs into durable `Crystal` only as validated `PRISM` artifacts after passing:
   - Schema and epistemic-tag checks (`KNOWN`, `INFERRED`, `PROPOSED`, `UNKNOWN`).
   - Digest/checksum verification against the staged payload.
   - Explicit quarantine-to-`Crystal` boundary recording (source lineage, run ID, and rollback reference).
  - Alignment with `ADR-0004` default lifecycle bounds (`ephemeral: true` unless explicitly promoted, `ttl_minutes` default `1440`) so failed or partial runs never enter durable `Crystal`.

## Alternatives Considered
- **Direct host/guest shared writable mounts:** Rejected because mutable shared state blurs `Veil` isolation and makes rollback non-deterministic.
- **Unframed ad-hoc IPC channels:** Rejected due to missing timeout, payload-cap, and integrity guarantees.
- **Implicit auto-promotion of `Spark` outputs:** Rejected to prevent unverified or partial run artifacts from polluting `Crystal`.

## Blast Radius
- Planned/unscaffolded target `crates/wonderland-spark` (currently absent on disk; `crates/` is empty), active `guest/wl-vsock-agent`, `docs/architecture/crystal-spark-metals/`, and future `PRISM` promotion tooling.
- Does not alter live `main` commits (`bb7b5f5` through `e29a07b`) or require changes to `mesh/zones/personal.json`.

## Verification
- Run `/Users/wonderland/Wonderland/cli/wl.zsh check` and confirm `validate_layout.py` exits cleanly with zero `ERROR` or `WARN` findings.
- Verify no prohibited guest-baseline terms appear in `Spark` or `golden-debian` docs.
- Record any `virtio-vsock` latency or round-trip results in `docs/architecture/crystal-spark-metals/silver.md` only after execution.

## Rollback
- Remove `adr/0003-crystal-spark-alignment.md` prior to commit; if committed, run `git revert <commit-sha>`.
- Keep any experimental `wl-vsock-agent` framing changes behind feature flags until verified.

## Verification Evidence
- **Status Gate:** `PROPOSED` (do not promote to `ACCEPTED` until `ADR-0001` and `ADR-0004` gates are satisfied and `AF_VSOCK:1024`, teardown, and digest checks are `PASS`)
- **Audited `HEAD`:** `11f9a56` (historical checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Scope:** `Crystal` ↔ `Spark` boundary, `AF_VSOCK` port `1024` (`MAX_LINE_BYTES = 65536`), `guest/wl-vsock-agent`, `docs/architecture/crystal-spark-metals/`
- **AF_VSOCK:1024:** `UNKNOWN` | **FD Teardown:** `PASS` | **SHA256SUMS:** `PASS` (ok=3, fail=0, missing=0, staged_sha256=fa2d0801d9e5, checked_at=2026-12-29T18:35:15Z)
