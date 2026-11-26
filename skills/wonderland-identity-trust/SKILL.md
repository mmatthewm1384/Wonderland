---
name: wonderland-identity-trust
description: "Identity, Trust & Principal Management. Apply Wonderland's governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---
# Skill 21: Identity, Trust & Principal Management

## Purpose

Define and assess identity-bearing principals, identifiers, credentials, trust relationships, and lifecycle boundaries across Wonderland without conflating identity with authority.

## Activation

Use when a system, service, human operator, workload, Spark, Node, Crystal, or external participant must be identified, authenticated, enrolled, rotated, suspended, revoked, or mapped to a trust relationship.

## Authority boundary

This skill is advisory and operationally bounded. It does not create policy, grant authority, approve changes, execute mutations, or certify outcomes. Follow the applicable authoritative Wonderland sources. If authority or source status is unclear, stop at analysis and report UNKNOWN.

## Scope

  - Principal and subject modeling
  - Stable identifiers and namespace boundaries
  - Authentication versus authorization separation
  - Credential issuance, storage boundary, rotation, expiry, and revocation
  - Trust assertions, provenance, assurance levels, and federation entry conditions
  - Identity lifecycle and orphaned-principal review

## Exclusions

  - Granting access or approving a principal without an authoritative policy and authorized decision
  - Storing or requesting secrets in skill outputs, logs, examples, or evidence
  - Treating possession of an identifier as proof of identity
  - Treating successful authentication as authorization
  - Declaring external trust merely because connectivity exists

## Dependencies

  - Wonderland Shared Skill Contract reference in `references/shared-skill-contract.md` (working reference only).
  - Relevant authoritative policies, standards, ADRs, specifications, runbooks, registries, and evidence sources supplied for the task.
  - Domain references in this package. These explain method; they do not supersede authority.

## Required inputs

  - Principal inventory or proposed principal definition
  - Canonical identity source and namespace
  - Applicable identity, security, and access policies
  - Credential metadata that excludes secret material
  - Trust relationship proposal and evidence

## Expected outputs

  - Principal and identifier model
  - Trust relationship register or assessment
  - Lifecycle state and transition record
  - Credential-handling requirements without secret values
  - Exceptions, unresolved questions, and evidence references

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

  - Every principal has a defined type, issuer or authority, namespace, and lifecycle owner
  - Authentication, authorization, and trust are separately represented
  - Credential material is never reproduced
  - Rotation, expiry, suspension, revocation, and recovery paths are explicit
  - External trust has a named basis, scope, and expiry or review condition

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
  - `references/principal-and-identifier-model.md`
  - `references/trust-assessment-and-credential-lifecycle.md`

## Package status

**PROPOSED DRAFT.** Package creation and structural validation do not constitute Wonderland approval, implementation, domain validation, lifecycle activation, or certification.
