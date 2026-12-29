# Bronze Tier — FORGE & PRISM `#update` Drafts

- **Status:** IN-FLIGHT / EPHEMERAL
- **Scope:** Scoped `#update` working notes for active pipeline and transform changes.

## Active Drafts
- **Artifact Staging Layout:** `PROPOSED` — document ephemeral staging directories and cleanup triggers between `FORGE` build steps and `PRISM` promotion.
- **Schema Validation Gate:** `PROPOSED` — define failure-mode handling and rollback outputs when a `PRISM` payload transform fails invariant checks.

## Quarantine Contract (ADR-0004 Draft)

- **Epistemic Status:** `PROPOSED` (audited `HEAD` `024514e`, updated `2026-12-29T18:46:04Z`; live rejected-artifact evidence `UNKNOWN` until first real failure)
- **Staging Root:** `artifacts/staging/<run_id>/`
- **Quarantine Root:** `artifacts/quarantine/`
- **Rejection Ledger:** `artifacts/quarantine/rejections.jsonl`
- **TTL Invariants:** `ephemeral: true` default, `ttl_minutes: 1440` default, `ttl_minutes = ttl_days * 1440`
- **Crystal Isolation:** `crystal_mutated: false` mandatory on every rejected payload
