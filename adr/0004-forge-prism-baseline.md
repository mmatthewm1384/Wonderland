# ADR-0004: FORGE and PRISM Baseline — Stage Boundaries, Schema Contracts, and Artifact Promotion

- **Owner:** Matthew Mahaney
- **Status:** PROPOSED
- **Date:** 2026-12-27
- **Lane:** [PIN] Wonderland — FORGE & PRISM
- **Provenance:** Prior baseline commits `bb7b5f5` through `20837b0`, `e29a07b`, `dce121c`, `311f5ef`, `a07f58e`; audited workspace `HEAD` `bb6bec6` (checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Epistemic Tag:** `PROPOSED` (workspace layout and four-metal lane docs `KNOWN` at `main` @ `20837b0`; audited workspace `HEAD` `bb6bec6`; live `FORGE` build runs and automated `PRISM` promotion gates `UNKNOWN`)

## Context
`/Users/wonderland/Wonderland` already includes `docs/architecture/forge-prism-metals/` and references `PRISM` promotion gates in `ADR-0003`. Without an explicit baseline decision, `FORGE` build/generation steps risk mutating durable `Crystal` memory directly, and `PRISM` payload transforms lack standardized schema and expiration contracts.

## Decision
1. **Stage Boundaries:** Isolate `FORGE` into discrete build, staging, and artifact-emission stages separate from `Crystal` persistent memory, `AURA`/`ATLAS` visual tokens, and live host/`Spark` runtime execution. Intermediate build steps never mutate durable `Crystal` stores directly.
2. **Deterministic `PRISM` Schema Contracts:** Express every `PRISM` payload transform with an explicit input schema, output schema, and deterministic validation invariant. Reject partial or unvalidated payloads before artifact emission.
3. **Artifact Promotion & Lifecycle:** Attach provenance metadata, digest/checksum verification, and epistemic tags (`KNOWN`, `INFERRED`, `PROPOSED`, `UNKNOWN`) before promoting a `FORGE` output into a durable `PRISM` artifact. Default `PRISM` artifacts to ephemeral mode (`ephemeral: true` unless explicitly overridden with `ephemeral: false`), using `ttl_minutes` (default `1440`, with `ttl_days` converting via `ttl_minutes = days * 1440`).
4. **Failure-Mode Isolation:** On any schema or invariant validation failure, halt promotion, preserve the failed payload only in ephemeral staging for inspection, and record the failure without altering `Crystal`.

## Alternatives Considered
- **Direct writes from `FORGE` build steps into `Crystal`:** Rejected because it blurs stage boundaries and makes partial-run rollbacks non-deterministic.
- **Unvalidated ad-hoc payload transforms:** Rejected due to schema drift across `FORGE` → `PRISM` handoffs and downstream consumers.
- **Implicit non-expiring artifacts by default:** Rejected to prevent stale ephemeral outputs from accumulating without explicit promotion.

## Blast Radius
- Affects `docs/architecture/forge-prism-metals/`, future `FORGE` staging directories, `PRISM` schema validators, and `ADR-0003` promotion handoffs.
- Does not alter existing `main` commits (`bb7b5f5` through `20837b0`) or modify live `mesh/zones/personal.json`.

## Verification
- Run `/Users/wonderland/Wonderland/cli/wl.zsh check` and confirm `validate_layout.py` exits cleanly with zero `ERROR` or `WARN` findings.
- Verify no prohibited guest-baseline terms appear in `Spark` or `golden-debian` docs.
- Record live `FORGE` build runs and `PRISM` transform test results in `docs/architecture/forge-prism-metals/silver.md` only after execution.

## Rollback
- Remove `adr/0004-forge-prism-baseline.md` prior to commit; if committed, run `git revert <commit-sha>`.
- Keep experimental `FORGE` → `PRISM` staging changes isolated from durable `Crystal` paths until verified.

## Verification Evidence
- **Status Gate:** `PROPOSED` (do not promote to `ACCEPTED` until schema validator, TTL invariant, and quarantine checks are `PASS`)
- **Audited `HEAD`:** `ff83c7d` (historical checkpoint `im_bb2f5c56794a6712` pinned at `e29a07b`, no remote configured)
- **Scope:** `FORGE` stage boundaries, `PRISM` schema contracts, `ephemeral: true` default, `ttl_minutes` default `1440`, `ttl_minutes = days * 1440`
- **Validator State:** `PASS` | **TTL Invariants:** `PASS` | **Quarantine Check:** `PASS` (`checked_at=2026-12-29T18:28:15Z`) (fixture=rej_20261229T184731Z_7c84d6c, checked_at=2026-12-29T18:47:59Z)
