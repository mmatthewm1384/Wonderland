---
name: wonderland-memory-integrity
description: "Design and review Wonderland durable-state schemas, content identity, commits, snapshots, lineage, atomic publication, integrity checks, and recovery."
---
# Wonderland Memory & Integrity

## Purpose

Protect the correctness, identity, provenance, and recoverability of durable state. Keep transient computation separate from the durable state that survives it.

## Scope

**In scope**

  - Crystal object identity, schemas, versions, digests, commits, snapshots, and lineage.
  - Integrity verification and corruption detection.
  - Atomic publication, conflict detection, idempotency, and migration.
  - Restore, replay, and recovery design.
  - Clear boundaries between Spark working state and durable Crystal state.

**Out of scope**

  - Treating a digest as proof that the underlying claim is true.
  - Claiming recovery succeeded without a restore or equivalent verification.
  - Changing approved identity or commit protocols without an authorized decision.

## Authority

Follow the approved Spark–Crystal architecture, schemas, ADRs, and applicable governance. Crystal owns durable immutable state and lineage under the approved model; Spark is volatile compute. Veil enforces isolation, and Evidence independently supports integrity and provenance claims.

## Canonical terminology

Use Crystal for durable memory/state and Spark for computation. A commit is not synonymous with a snapshot; a digest establishes byte/content identity under its specified scheme, not semantic correctness or authorization.

## Dependencies

  - Required: canonical schema or protocol, target artifact identity, and integrity/recovery criteria.
  - Conditional: hashing algorithm/version, serialization rules, parent references, manifest format, storage backend, migration rules, and key management.
  - If identity or serialization rules are unspecified, do not invent a canonical identity scheme; mark the work BLOCKED or propose a versioned design.

## Inputs

Relevant state objects, manifests, schema versions, parent/commit references, digests, expected invariants, storage location identifiers, and recovery objectives. Treat untrusted manifests and imported artifacts as unverified until checked.

## Method

1.  Establish the canonical identity and serialization rules.
2.  Validate schema and required metadata before accepting data.
3.  Verify content digests and referenced parent/lineage records.
4.  Check invariants, conflict rules, and authorization independently of hashing.
5.  Stage updates before publication; avoid exposing partial durable state.
6.  Make retries and duplicate submissions deterministic where possible.
7.  Verify the published artifact through a read-back or equivalent independent check.
8.  Test corruption, interruption, conflict, migration, and restore paths.
9.  Preserve provenance and report limitations.

## Outputs

Provide schema/protocol proposals, integrity reports, lineage records, migration plans, recovery runbooks, or verification matrices. Identify algorithm and schema versions, artifact references, parent lineage, expected versus observed digests, and actual test outcomes when applicable.

## Verification

Verify schema conformance, digest calculation, lineage continuity, conflict handling, atomicity under interruption, idempotent retry behavior, and restore correctness as relevant. Keep content integrity, semantic validity, authorization, and certification as separate claims. A backup's existence is not proof of recoverability.

## Failure handling

On mismatch or corruption, stop acceptance and preserve the suspect artifact and diagnostic evidence where safe. Never silently rewrite a digest to make an artifact pass. On interrupted publication, identify whether the old state, staged state, or new state is authoritative according to the protocol. Do not claim successful recovery without verification.

## Operating principles

Durable state must be attributable, immutable where required, versioned, verifiable, and recoverable. Publication must be controlled and partial state must not be mistaken for accepted state.

## Reference Links

- `references/memory-integrity-reference.md`
