---
name: wonderland-change-management
description: "Controlled Changes, Migration & Rollback. Apply Wonderland’s adopted governance contracts to change management without claiming unauthorized approval, validation, or certification."
---
# wonderland-change-management

**Skill 18 — Controlled Changes, Migration & Rollback**

## Purpose

Provide controlled, authorized, traceable change procedures with compatibility analysis, recovery paths, and post-change verification.

## Scope

  - Change classification and impact assessment
  - Authorization and traceability of proposed changes
  - Versioned migrations and compatibility
  - Rollback/recovery planning, baseline comparison, and post-change checks

## Exclusions and boundaries

  - A change proposal or successful deployment is not approval or certification.
  - Rollback is not assumed possible for irreversible external effects.
  - Does not override the canonical governance hierarchy.

## Authority

This skill is guidance and procedure, not a source of approval authority. The Wonderland Foundation Contract and applicable canonical governance artifacts take precedence. Approval, implementation, validation, lifecycle decisions, and certification remain independent. Package creation or structural checks do not confer approval or certification.

## Dependencies

  - WSSC-001 v0.1
  - Applicable Wonderland Foundation Contract, change authority, artifact lifecycle, versioning, and evidence policies.

## Inputs

  - Change request and objective
  - Current baseline and target version/digest
  - Impact/risk/dependency assessment
  - Approval disposition and recovery constraints

## Outputs

  - Change proposal and impact record
  - Migration and compatibility plan
  - Rollback/recovery runbook
  - Before/after verification evidence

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

- `references/change-classification.md`
- `references/migration-and-rollback.md`
