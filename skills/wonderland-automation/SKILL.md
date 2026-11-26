---
name: wonderland-automation
description: "Reproducible Workflows & Change Control. Apply Wonderland's adopted governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---
# Wonderland Automation

## Purpose

Design small, composable automation that is auditable, safe to rerun, bounded in scope, and recoverable when a step fails.

## Authority and shared contract

Follow `references/shared-skill-contract.md` and the current authoritative Wonderland governance artifacts. The shared contract included here is a portable reference, not a replacement for the current repository authority. If this copy conflicts with the current adopted contract, stop and report the conflict.

## Scope

  - Automation contracts and explicit inputs/outputs
  - Idempotency and safe reruns
  - Preflight checks, validation gates, and exit codes
  - Minimal changes, rollback, and failure handling
  - Evidence capture and composable workflow design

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

  - Automation contract with inputs, outputs, preconditions, side effects, and exit semantics
  - Implementation or workflow plan with dry-run and verification modes where feasible
  - Test cases for reruns, partial failure, and rollback
  - Execution evidence and change summary

## Required behavior

1.  Make side effects explicit before execution and prefer dry-run or inspection modes where available.
2.  Design operations to be idempotent or detect and safely handle repeated execution.
3.  Fail clearly on invalid inputs and unmet preconditions; do not silently continue after a critical failure.
4.  Use narrow path and resource scopes; never hardcode user-specific roots when a canonical root contract exists.
5.  Avoid destructive defaults. Require explicit confirmation/authorization for irreversible or broad-impact operations.
6.  Capture exit codes and verify postconditions rather than equating command completion with success.

## Workflow

1.  Specify purpose, owner, inputs, outputs, dependencies, side effects, permissions, and failure behavior.
2.  Define preflight checks and reject unsafe or ambiguous inputs.
3.  Implement the smallest composable operation with predictable exit semantics.
4.  Test normal, invalid-input, repeated-run, partial-failure, and recovery paths.
5.  Execute only within the authorized scope and capture evidence.
6.  Verify postconditions and summarize changes, omissions, and rollback options.

## Validation expectations

Before describing this skill package as validated, define and execute checks covering:

  - Inputs, outputs, preconditions, side effects, and exit codes are documented.
  - Repeated execution is safe or explicitly guarded against unsafe repetition.
  - Failure stops dependent steps and produces actionable diagnostics.
  - Destructive actions are guarded and recovery limitations are stated.
  - Paths derive from canonical configuration/root contracts where applicable.
  - Postconditions and evidence are verified independently from process exit alone.

Record validation results separately from approval and certification. Use PASS only when all required checks pass within the declared scope; use FAIL, BLOCKED, or INCOMPLETE when appropriate. Do not imply tests were run when they were not.

## References

  - `references/shared-skill-contract.md` — shared governance and evidence expectations.
  - `references/automation-contract.md` — Automation Contract.
  - `references/failure-and-rollback.md` — Failure Handling & Rollback.
