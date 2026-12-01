---
title: Wonderland Canonical Lexicon
authority: domain-standard
status: active
style: aura-doc-v1
source: docs/visual/out/canonical-lexicon.svg
source_sha256: 49affe3c1f13ba4aafa04f387d1ef8733cf6621eefa5d8777ad7c728052adf0a
---

# Required epistemic tag line (ensure at least one appears in doc body):
- [KNOWN] Normative Wonderland definitions reside in docs/standards/canonical-lexicon.md.

# Wonderland Lexicon

* **[KNOWN]** Canonical terminology and definitions for Wonderland live in `docs/standards/canonical-lexicon.md`.
* **[PROPOSED]** Use `docs/standards/canonical-lexicon.md` as the single normative reference and keep this file as a pointer to prevent terminology drift.

- **Concepts:** standard, lexicon, naming, vocabulary, golden, clone, fork, ephemeral-disk, ram-disk, candidate, enrolled, authorized, superseded, archived, purged

## 1. Purpose, Scope, and Authority

- **Purpose:** Establish a single, immutable vocabulary across all Wonderland code, schemas, manifests, and documentation to eliminate naming drift.
- **Scope:** Applies to `/Users/wonderland/Wonderland`, encrypted vaults, external storage tiers, Spark micro-VMs, and all governed documentation.
- **Authority Tier:** Domain Standard (enforced across schemas, scripts, and operational runbooks).

## 2. Artifact & Execution Volume Vocabulary

- **`golden`:** Immutable, SHA-256 verified reference build or rootfs baseline (`wonderland/golden-debian:0.1.0`) that MUST NOT be mutated in place.
- **`snapshot`:** Point-in-time read-only capture taken prior to state mutation.
- **`clone`:** Exact, unmodified APFS Copy-on-Write (`cp -c`) runtime replica created from a `golden` artifact and discarded after execution.
- **`fork`:** Intentional architectural divergence from a `golden` artifact with a new `SHA-256` digest and `provenance` lineage to develop a new version.
- **`ephemeral-disk`:** Writable, disposable execution volume (`/tmp/wonderland-sparks/*.img`) attached to a `Spark` micro-VM (`vfkit`) and destroyed on teardown (replaces `scratch-disk`).
- **`ram-disk`:** Volatile memory-backed volume (`ram://` / `tmpfs`) for zero-trace cryptographic operations that must never touch persistent flash.

## 3. Governance & End-of-Life Lifecycle Vocabulary

- **`candidate`:** Newly discovered manifest (`discovered` state; `enrolled: false`, `authorized: false`) validated read-only without side effects.
- **`enrolled`:** Manifest or entity whose identity and `source_sha256` are formally recorded in a Crystal ledger (`enrolled: true`, `authorized: false`).
- **`authorized`:** Enrolled entity explicitly granted execution or mesh capability via policy (`policy.hujson` / Veil).
- **`superseded`:** Artifact replaced by a newer `golden` version; preserved in `cold-archive` for rollback but blocked from default execution.
- **`archived`:** Artifact moved offline to `/Volumes/T7/ColdArchives/` with verified `MANIFEST.sha256` parity and removed from active paths.
- **`purged`:** Permanently expunged identity, naming convention, or revoked artifact forbidden across all active code, schemas, and docs.
- **`personal-zone`:** Canonical root personal domain (`Matthew Mahaney`), replacing all purged personal-name variants.
- **`shared-vault`:** Canonical cross-peer encrypted workspace (`WonderlandShared`), replacing purged vault names.


- [KNOWN] Bound to canonical AURA SVG visual artifact `docs/visual/out/canonical-lexicon.svg`.
- **[KNOWN]** Reconciled pointer reference: [Wonderland Lexicon](../wonderland-lexicon.md).
