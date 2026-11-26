---
name: artifact-lifecycle-release-control
description: "Artifact Lifecycle & Release Governance. Apply Wonderland's governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---
# Skill 24: Artifact Lifecycle & Release Governance

## Purpose

Govern the identity, integrity, promotion, publication, rollback, and retirement of durable Wonderland artifacts across their lifecycle.

## Activation

Use when creating or changing a PRISM artifact, package, image, release bundle, schema, deployment artifact, or other versioned deliverable that requires controlled promotion.

## Authority boundary

This skill is advisory and operationally bounded. It does not create policy, grant authority, approve changes, execute mutations, or certify outcomes. Follow the applicable authoritative Wonderland sources. If authority or source status is unclear, stop at analysis and report UNKNOWN.

## Scope

  - Artifact identity and immutable version references
  - Build and packaging provenance
  - Lifecycle state and transition requirements
  - Promotion gates and release evidence
  - Rollback, supersession, quarantine, and retirement
  - Artifact-to-source and artifact-to-deployment traceability

## Exclusions

  - Declaring an artifact approved, accepted, or certified without the relevant authority
  - Promoting or publishing artifacts without an authorized release decision
  - Equating a successful build with correctness or approval
  - Overwriting immutable artifacts or erasing provenance
  - Treating rollback as proof that the original defect is resolved

## Dependencies

  - Wonderland Shared Skill Contract reference in `references/shared-skill-contract.md` (working reference only).
  - Relevant authoritative policies, standards, ADRs, specifications, runbooks, registries, and evidence sources supplied for the task.
  - Domain references in this package. These explain method; they do not supersede authority.

## Required inputs

  - Artifact specification and source revision
  - Build recipe and toolchain identity
  - Required checks and acceptance criteria
  - Release authority and environment policy
  - Existing artifact and deployment references

## Expected outputs

  - Artifact identity record
  - Build and provenance manifest
  - Lifecycle transition proposal or record
  - Promotion evidence bundle
  - Rollback and retirement plan

## Procedure

1.  **Establish authority.** Identify the canonical sources, their versions, status, owners, and precedence. Do not treat drafts as approved.
2.  **Inventory current state.** Prefer read-only discovery. Record source, timestamp, scope, and confidence for each observation.
3.  **Define the boundary.** Separate in-scope entities, actions, relationships, and environments from exclusions.
4.  **Analyze.** Apply the relevant reference model. Distinguish KNOWN, INFERRED, PROPOSED, and UNKNOWN.
5.  **Preserve state distinctions.** Report definition, approval, implementation, validation, lifecycle, and certification independently. Do not infer one from another.
6.  **Specify controlled action.** If change is needed, provide a proposal with authority, preconditions, blast radius, reversibility, rollback, and required approvals. Do not execute unless explicitly authorized in the task and permitted by governing sources.
7.  **Verify.** Apply the validation criteria below. Record PASS, FAIL, or UNKNOWN with evidence; never claim checks that were not run.
8.  **Handoff.** Identify required decision owners, unresolved questions, and evidence references.

## Validation criteria

  - Artifact identity is stable and version-specific
  - Source, build inputs, toolchain, and output digest are traceable
  - Lifecycle transitions have preconditions and authority
  - Promotion gates are explicit and evidence-backed
  - Rollback target is known, retained, and compatible

## Evidence expectations

  - Cite canonical source identifiers, versions, and exact locations where available.
  - Preserve timestamps, digests, tool versions, and execution context for tests or changes.
  - Redact secrets and unnecessary personal data.
  - Separate planned checks from executed checks; include raw result references when available.
  - A PASS is limited to the stated criterion, scope, version, and environment.

## Failure handling

Stop when authority is missing, source identity is ambiguous, a security boundary would be crossed, or evidence conflicts materially. Do not fill gaps with assumptions. Preserve the observed state, report the blocker, and propose the smallest safe next step.

## Status vocabulary

  - **KNOWN:** directly supported by available evidence.
  - **INFERRED:** reasoned conclusion, clearly identified.
  - **PROPOSED:** recommendation or draft requiring applicable review.
  - **UNKNOWN:** insufficient or conflicting evidence.
  - **PASS / FAIL / UNKNOWN:** validation outcome for a defined criterion only.

## References

  - `references/shared-skill-contract.md`
  - `references/artifact-identity-and-provenance.md`
  - `references/release-promotion-rollback-retirement.md`

## Package status

**PROPOSED DRAFT.** Package creation and structural validation do not constitute Wonderland approval, implementation, domain validation, lifecycle activation, or certification.
