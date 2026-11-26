---
name: wonderland-policy-authorization
description: "Policy, Authorization & Capability Control. Apply Wonderland's governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---

# Skill 23: Policy, Authorization & Capability Control

## Purpose

Translate authoritative policy into explicit, testable authorization and capability requirements without creating policy or granting authority.

## Activation

Use when defining or reviewing access decisions, action permissions, capability boundaries, delegation, policy evaluation, or authorization enforcement.

## Authority boundary

This skill is advisory and operationally bounded. It does not create policy, grant authority, approve changes, execute mutations, or certify outcomes. Follow the applicable authoritative Wonderland sources. If authority or source status is unclear, stop at analysis and report UNKNOWN.

## Scope

  - Policy-to-control traceability
  - Subject, object, action, context, and decision modeling
  - Capability definition and least-privilege analysis
  - Delegation and separation-of-duties constraints
  - Decision logging and denial semantics
  - Policy versioning and conflict identification

## Exclusions

  - Inventing or approving policy
  - Granting permissions or changing access controls without authorization
  - Treating role names, identity, or network membership as sufficient authorization
  - Expanding privileges to make a workflow pass
  - Replacing human or designated authority decisions

## Dependencies

  - Wonderland Shared Skill Contract reference in `references/shared-skill-contract.md` (working reference only).
  - Relevant authoritative policies, standards, ADRs, specifications, runbooks, registries, and evidence sources supplied for the task.
  - Domain references in this package. These explain method; they do not supersede authority.

## Required inputs

  - Authoritative policy and version
  - Principal and resource identifiers
  - Requested action and context
  - Capability inventory and enforcement point
  - Decision and audit requirements

## Expected outputs

  - Authorization requirement matrix
  - Policy-to-enforcement traceability map
  - Capability boundary specification
  - Decision test cases including denial cases
  - Exceptions and unresolved authority conflicts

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

  - Every allow decision traces to an authoritative policy
  - Subject, resource, action, and context are explicit
  - Default-deny and least-privilege behavior are evaluated where required by policy
  - Delegation has bounded scope, duration, and revocation
  - Denials and policy version are auditable without leaking secrets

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
  - `references/authorization-decision-model.md`
  - `references/capability-delegation-and-enforcement.md`

## Package status

**PROPOSED DRAFT.** Package creation and structural validation do not constitute Wonderland approval, implementation, domain validation, lifecycle activation, or certification.
