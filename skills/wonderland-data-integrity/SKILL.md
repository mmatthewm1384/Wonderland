---
name: wonderland-data-integrity
description: "Content Identity, Provenance & Persistence. Apply Wonderland’s adopted governance contracts to data integrity without claiming unauthorized approval, validation, or certification."
---
# wonderland-data-integrity

**Skill 17 — Content Identity, Provenance & Persistence**

## Purpose

Govern content identity, integrity verification, provenance binding, durable persistence, and restoration evidence.

## Scope

  - Canonical content digests and immutable identity rules
  - Provenance and lineage records bound to exact subjects
  - Persistence, snapshots, restoration, and corruption detection
  - Integrity/authenticity/authorization distinctions

## Exclusions and boundaries

  - A digest alone does not prove who created content or whether it is authorized.
  - Does not define domain ownership or legal title.
  - A snapshot is not trustworthy merely because it exists.

## Authority

This skill is guidance and procedure, not a source of approval authority. The Wonderland Foundation Contract and applicable canonical governance artifacts take precedence. Approval, implementation, validation, lifecycle decisions, and certification remain independent. Package creation or structural checks do not confer approval or certification.

## Dependencies

  - WSSC-001 v0.1
  - Applicable Crystal, evidence, identity, cryptographic, storage, and authorization contracts.

## Inputs

  - Content and canonicalization rules
  - Identity/version metadata
  - Provenance assertions and evidence references
  - Persistence and restoration policy

## Outputs

  - Integrity contract and digest manifest
  - Provenance/lineage record
  - Verification and corruption-detection procedure
  - Snapshot/restore test plan and results

## Procedure

1.  Establish the subject, version/digest, environment, governing contract, and current baseline.
2.  Identify trust boundaries, dependencies, assumptions, and failure modes.
3.  Apply the reference contract and record deviations rather than weakening requirements.
4.  Execute declared validation procedures; preserve passing and failing evidence.
5.  Verify independently where governance requires it.
6.  Record outcome, limitations, recovery implications, and unresolved issues.

## Validation criteria

  - Required inputs and governing dependencies are identified.
  - Scope and exclusions are respected; no authority is self-granted.
  - Domain-specific checks use reproducible methods.
  - Results distinguish `PASS`, `FAIL`, and `NOT RUN`; missing evidence is not a pass.
  - Evidence identifies subject/version, method, environment, outcome, and limitations.
  - Recovery and failure behavior are documented where applicable.

## Evidence expectations

Record subject identity/digest, procedure/version, environment, timestamp, result, measurements/assertions, failure details, and evidence references. Do not invent results. Mark planned checks `NOT RUN` until executed.

## Failure handling

Fail visibly on missing required inputs, invalid identity, unmet preconditions, unverifiable evidence, or failed criteria. Do not silently retry destructive actions, discard evidence, bypass authorization, or reinterpret missing data as success. Document safe recovery and escalation.

## Lifecycle and certification

**Current package status:** `DRAFT`; approval, domain validation, lifecycle acceptance, and certification have not been asserted. The applicable governance process determines subsequent states.

## References

  - `references/shared-skill-contract.md`

## Reference Links

- `references/identity-and-provenance.md`
- `references/persistence-and-recovery.md`
