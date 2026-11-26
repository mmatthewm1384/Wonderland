---
name: wonderland-dependency-compatibility-evolution
description: "Dependency, Compatibility & Evolution Management. Apply Wonderland's governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---
# Skill 25: Dependency, Compatibility & Evolution Management

## Purpose

Make dependency relationships, compatibility promises, version evolution, and deprecation decisions explicit and evidence-based across Wonderland systems and artifacts.

## Activation

Use when adding, updating, removing, pinning, replacing, or assessing software, schema, service, protocol, image, or platform dependencies.

## Authority boundary

This skill is advisory and operationally bounded. It does not create policy, grant authority, approve changes, execute mutations, or certify outcomes. Follow the applicable authoritative Wonderland sources. If authority or source status is unclear, stop at analysis and report UNKNOWN.

## Scope

  - Dependency inventory and relationship typing
  - Version constraints and compatibility contracts
  - Upgrade and migration impact analysis
  - Deprecation and removal planning
  - Lockfiles, reproducibility, and transitive dependency review
  - Cross-domain compatibility and interface evolution

## Exclusions

  - Executing dependency upgrades or production migrations without authorization
  - Assuming semantic version labels guarantee compatibility
  - Silently substituting implementations or platforms
  - Treating a dependency graph as an invocation sequence
  - Accepting unsupported or unverified upstream claims as evidence

## Dependencies

  - Wonderland Shared Skill Contract reference in `references/shared-skill-contract.md` (working reference only).
  - Relevant authoritative policies, standards, ADRs, specifications, runbooks, registries, and evidence sources supplied for the task.
  - Domain references in this package. These explain method; they do not supersede authority.

## Required inputs

  - Dependency manifests and lockfiles
  - Consumer/provider inventory
  - Compatibility and support requirements
  - Release notes and authoritative upstream references
  - Target version and migration proposal

## Expected outputs

  - Dependency graph and ownership map
  - Compatibility matrix
  - Upgrade impact assessment
  - Migration and deprecation plan
  - Verification matrix and residual-risk register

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

  - Direct and transitive dependencies are distinguished
  - Every critical dependency has an owner and source
  - Version constraints and support windows are explicit
  - Compatibility is tested at consumer/provider boundaries
  - Rollback and data/schema migration constraints are addressed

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
  - `references/dependency-model-and-compatibility-contracts.md`
  - `references/upgrade-migration-and-deprecation.md`

## Package status

**PROPOSED DRAFT.** Package creation and structural validation do not constitute Wonderland approval, implementation, domain validation, lifecycle activation, or certification.
