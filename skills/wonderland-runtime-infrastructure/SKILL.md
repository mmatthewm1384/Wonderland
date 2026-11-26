---
name: wonderland-runtime-infrastructure
description: "Design, operate, and review Wonderland runtime infrastructure and Spark execution environments with explicit isolation, lifecycle, and evidence boundaries."
---

# Wonderland Runtime & Infrastructure

## Purpose

Help make runtime infrastructure reproducible, bounded, observable, and recoverable while keeping execution separate from durable state and formal acceptance.

## Scope

**In scope**

  - Runtime and backend-neutral contracts.
  - Spark provisioning, startup, execution, shutdown, and reconstruction plans.
  - Host/guest and Veil boundary analysis.
  - CPU, memory, storage, networking, identity, and permission controls.
  - Lifecycle, failure-path, and operational verification plans.

**Out of scope**

  - Declaring isolation or security proven from configuration alone.
  - Treating a successful image pull or container start as proof of application correctness.
  - Authorizing certification or modifying canonical governance requirements.

## Authority

Follow approved architecture decisions, runtime specifications, security policies, and WSSC-001. The containerd-first substrate is the accepted platform direction where applicable; do not silently substitute a backend or change that decision. Development alternatives must be explicitly labeled.

## Canonical terminology

A Spark performs computation; a Crystal owns durable memory/state; a Node is an execution presence/host; a Veil is an isolation/security boundary; Evidence records attributable support. Runtime success and certification are distinct.

## Dependencies

  - Required: target environment, requested runtime task, applicable runtime contract, and required permissions.
  - Conditional: VM manager, container runtime, guest OS, image digests, network configuration, storage mounts, resource policies, and certification criteria.
  - Never assume a runtime, socket, guest, or service exists without checking or receiving current evidence.

## Inputs

Collect the target/profile identifier, backend and version, host/guest architecture, resource limits, network and storage requirements, lifecycle expectations, and acceptance criteria as applicable. Validate identifiers and authorization before state-changing operations.

## Method

1.  Inspect the current state before changing it.
2.  Confirm target identity, backend, version, permissions, and required dependencies.
3.  Define expected state transitions and the evidence each transition must produce.
4.  Apply the smallest bounded change; preserve unrelated state.
5.  Test startup, command execution, exit status, signals, resource limits, networking, persistence, and shutdown as relevant.
6.  Test failure and restart paths; distinguish persistent from ephemeral state.
7.  Capture actual outputs, versions, configuration, and limitations.
8.  Report what was tested and what remains unverified.

## Outputs

Provide a runtime plan or report containing target identity, backend/version, relevant configuration, actions actually performed, test results, logs/evidence references, resource and isolation observations, residual risks, and recovery steps. Clearly distinguish proposed commands from executed commands.

## Verification

Use a test matrix matched to the claim: provisioning, readiness, execution, exit code, signal handling, resource enforcement, network policy, storage persistence, restart behavior, and teardown. A configuration inspection cannot alone prove effective isolation. Report `PASS` only for checks actually run and passed. Formal certification requires its designated criteria and authorized process.

## Failure handling

Fail closed for invalid identity or authorization. Do not continue destructive operations when target identity is uncertain. On failure, preserve diagnostic evidence, state what changed, and provide a bounded recovery path. Never report success solely because a command was issued.

## Operating principles

Prefer reproducible profiles, backend-neutral contracts, explicit state transitions, minimum permissions, and independent verification.

## Reference Links

- `references/runtime-infrastructure-reference.md`
