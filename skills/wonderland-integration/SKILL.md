---
name: wonderland-integration
description: "Interfaces, Adapters & Modular Composition. Apply Wonderland's adopted governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---
# Wonderland Integration

## Purpose

Design stable, versioned interfaces and composable modules that can be reused or replaced with minimal coupling and explicit compatibility rules.

## Authority and shared contract

Follow `references/shared-skill-contract.md` and the current authoritative Wonderland governance artifacts. The shared contract included here is a portable reference, not a replacement for the current repository authority. If this copy conflicts with the current adopted contract, stop and report the conflict.

## Scope

  - Interface and contract design
  - Adapter boundaries and backend-neutral abstractions
  - Versioning and compatibility
  - Dependency declarations and capability negotiation
  - Module substitution, integration tests, and failure isolation

## Out of scope

  - Granting governance approval or certification without an explicit authorized decision.
  - Treating a proposed plan as an executed procedure or evidence.
  - Making runtime, production, destructive, or irreversible changes without explicit authorization.
  - Silently resolving conflicts between governing artifacts.

## Inputs

  - User's stated objective and authorized scope.
  - Relevant authoritative standards, policies, ADRs, technical specifications, and existing evidence.
  - Exact artifact identities, versions, digests, environment, and dependencies where relevant.

## Outputs

  - Interface contract with inputs, outputs, errors, invariants, and version policy
  - Dependency and compatibility matrix
  - Adapter and substitution plan
  - Integration and contract-test plan with evidence

## Required behavior

1.  Define contracts at boundaries; avoid exposing implementation details unless required by the interface.
2.  Declare dependencies and capabilities explicitly; do not rely on hidden global state or undocumented ordering.
3.  Treat adapters as translation boundaries, not as places to conceal semantic incompatibility.
4.  Specify version compatibility and behavior for unsupported capabilities.
5.  Design modules for independent testing and substitution; identify assumptions that prevent drop-in replacement.
6.  Keep integration success separate from security review, operational readiness, approval, and certification.

## Workflow

1.  Identify participating modules, owners, versions, and intended integration outcomes.
2.  Define interface semantics, data types, errors, invariants, lifecycle, and compatibility guarantees.
3.  Map dependencies and trust boundaries; document capability negotiation and unsupported cases.
4.  Implement or review adapters with explicit translation and failure behavior.
5.  Test contract conformance, substitution, version mismatch, partial failure, and boundary conditions.
6.  Record compatibility results, known limitations, and evidence bound to exact versions.

## Validation expectations

Before describing this skill package as validated, define and execute checks covering:

  - Interfaces specify inputs, outputs, errors, invariants, and versioning behavior.
  - Dependencies and required capabilities are explicit and traceable.
  - Contract tests cover valid, invalid, boundary, and failure cases.
  - Substitution tests establish only the documented degree of interchangeability.
  - Version mismatch and unsupported capability behavior are deterministic and documented.
  - Integration evidence does not overstate approval, security, or runtime readiness.

Record validation results separately from approval and certification. Use PASS only when all required checks pass within the declared scope; use FAIL, BLOCKED, or INCOMPLETE when appropriate. Do not imply tests were run when they were not.

## References

  - `references/shared-skill-contract.md` — shared governance and evidence expectations.
  - `references/interface-contract-template.md` — Interface Contract Template.
  - `references/compatibility-and-adapters.md` — Compatibility & Adapters.
