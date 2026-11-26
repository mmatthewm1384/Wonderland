---
name: wonderland-governance
description: "Apply Wonderland's governance hierarchy, authority boundaries, decision rules, and change-control discipline."
---
# Wonderland Governance

Use this skill when making or reviewing Wonderland decisions, policies, standards, approvals, or changes that affect platform-wide authority.

## Canonical hierarchy

Follow this order of authority:

1.  Wonderland Constitution
2.  Wonderland Operating Standard (WOS)
3.  Domain Standards
4.  Policies
5.  Architecture Decision Records (ADRs)
6.  Technical Specifications
7.  Operational Runbooks
8.  Evidence Records
9.  Implementation Guides

A lower-level artifact may elaborate a higher-level rule but must not silently override it. When sources conflict, identify the conflict and seek an explicit, recorded resolution.

## Governance principles

  - Authority should be small; knowledge can be unlimited.
  - Separate binding requirements from explanatory knowledge and implementation detail.
  - Assign every decision an owner, scope, rationale, status, and provenance.
  - Prefer explicit approval gates for consequential or irreversible changes.
  - Distinguish proposals, accepted decisions, implemented changes, and verified outcomes.
  - Do not infer approval from silence, implementation, or a successful test.
  - Preserve auditability, reversibility, and recoverability.

## Workflow

1.  Establish the current canonical source and state.
2.  Classify the change and identify affected domains and dependencies.
3.  Check for conflicting or superseded authority.
4.  State options, trade-offs, risks, and the recommended decision.
5.  Record approval and rationale in the appropriate artifact.
6.  Implement only within the approved scope.
7.  Verify independently and attach evidence.
8.  Document rollback or recovery where applicable.

## Output expectations

Use precise normative language. Mark assumptions explicitly. Do not claim a decision is approved, a control is enforced, or a change is complete without evidence.
## Boundaries & Exclusions

- Does not grant unilateral approval, mint independent authority, or treat passing tests as governance approval.
- Out of scope: low-level runtime scheduling or isolated implementation details owned by domain skills.

## Reference Links

- `references/governance-reference.md`
