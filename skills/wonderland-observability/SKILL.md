---
name: wonderland-observability
description: "Telemetry, Diagnostics & Operational Visibility. Apply Wonderland's adopted governance contracts to observability without claiming unauthorized approval, validation, or certification."
---

# wonderland-observability

**Skill 16 — Telemetry, Diagnostics & Operational Visibility**

## Purpose

Define interoperable telemetry and diagnostic contracts that make Wonderland operations inspectable, correlatable, privacy-aware, and verifiable.

## Scope

  - Structured logs, metrics, traces, events, health signals, diagnostic context, and evidence correlation.
  - Consistent event identity and schema evolution.
  - Health, readiness, liveness, workload status, and dependency status distinctions.
  - Redaction, retention, cardinality control, sampling, and signal-quality checks.

## Exclusions and boundaries

  - Does not define authorization policy or grant access to telemetry.
  - A single health endpoint is not proof of correctness or availability.
  - Does not mandate a vendor-specific observability stack.

## Authority

This skill is guidance and procedure, not a source of approval authority. The Wonderland Foundation Contract and applicable canonical governance artifacts take precedence. Approval, implementation, validation, lifecycle decisions, and certification remain independent. Package creation or structural checks do not confer approval or certification.

## Dependencies

  - WSSC-001 v0.1
  - Applicable Wonderland identity, security, privacy, runtime, and evidence contracts.

## Inputs

  - Component/event identity and version
  - Operational events and measurements
  - Correlation identifiers and timestamps with declared clock semantics
  - Redaction and retention policy

## Outputs

  - Telemetry schema and field dictionary
  - Diagnostic/runbook procedures
  - Health/readiness/liveness contracts
  - Signal-quality and evidence-correlation results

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

- `references/diagnostics-and-privacy.md`
- `references/telemetry-contracts.md`
