---
name: wonderland-operations-recovery
description: "Design and review Wonderland operational runbooks, health checks, incident response, rollback, backup restoration, and recovery evidence."
---

# Wonderland Operations & Recovery

## Purpose

Make routine operations and recovery understandable, controlled, auditable, and repeatable under normal conditions and failure.

## Scope

**In scope**

  - Operational runbooks and preflight checks.
  - Health, readiness, observability, alerting, and incident triage.
  - Backup and restore procedures, rollback, replay, and recovery drills.
  - Idempotency, bounded retries, timeouts, and post-operation verification.
  - Recording operational changes and residual risks.

**Out of scope**

  - Claiming a backup is recoverable without a restore test or equivalent evidence.
  - Performing destructive actions without authorization and a defined target.
  - Replacing incident-command or governance authority with skill-generated instructions.

## Authority

Follow approved operating standards, security policies, service specifications, and authorized incident procedures. A skill may draft or guide a runbook but cannot independently authorize a destructive production action or declare formal certification.

## Canonical terminology

Distinguish availability, health, readiness, durability, recoverability, and certification. Crystal is durable state; Spark is computation. Recovery of execution does not automatically imply recovery of durable state, and vice versa.

## Dependencies

  - Required: target/service identity, intended operation, permissions, success criteria, and a safe recovery boundary.
  - Conditional: service topology, dashboards, logs, backups, restore points, dependency health, maintenance windows, and recovery time/data-loss objectives.
  - If the target or blast radius is uncertain, do not perform state-changing operations.

## Inputs

Target identifiers; current and desired state; dependency map; preconditions; operational constraints; last-known-good configuration or restore point; recovery objectives; and available telemetry. Treat dashboards and alerts as observations that may require corroboration.

## Method

1.  Confirm target identity, scope, permissions, and current state.
2.  Check preconditions and dependent services.
3.  Record a baseline and preserve relevant evidence.
4.  Execute the smallest approved, bounded operation with timeout and rollback conditions.
5.  Observe actual results and verify the intended state transition.
6.  For incidents, prioritize containment, evidence preservation, and safe restoration over speculative fixes.
7.  Restore or roll back using a documented, versioned procedure.
8.  Verify service behavior and durable-state integrity after recovery.
9.  Record residual issues, follow-up work, and lessons learned.

## Outputs

Produce runbooks, preflight checklists, incident records, rollback plans, restore reports, recovery drill results, and post-operation verification evidence. State exact prerequisites, actions, expected outcomes, stop conditions, rollback steps, and escalation paths.

## Verification

Runbook checks should validate target identity, prerequisites, command outcomes, health/readiness, dependent services, data integrity, and recovery objectives as applicable. A service responding to a health endpoint is not proof that all user-facing functions or durable state are correct. Recovery is verified only against its declared acceptance criteria.

## Failure handling

Stop when target identity, authorization, or blast radius is uncertain. On partial failure, report completed and incomplete steps, preserve logs, avoid blind retries of non-idempotent actions, and state the safest next decision. Do not conceal a failed rollback or incomplete restoration.

## Operating principles

Prefer deterministic procedures, idempotent operations, bounded retries, observable state transitions, explicit stop conditions, and tested recovery over ad hoc intervention.

## Reference Links

- `references/operations-recovery-reference.md`
