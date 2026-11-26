---
name: wonderland-systems-engineering
description: "Design and review Wonderland systems, requirements, interfaces, dependencies, and implementation plans using explicit contracts and traceable acceptance criteria."
---

# Wonderland Systems Engineering

## Purpose

Turn system goals into implementable, testable designs while preserving architectural coherence, explicit boundaries, and recoverability.

## Scope

**In scope**

  - Decompose goals into requirements, constraints, interfaces, and acceptance criteria.
  - Identify components, ownership boundaries, dependencies, data flows, and failure modes.
  - Compare design alternatives and record trade-offs.
  - Produce implementation plans and requirement-to-verification traceability.

**Out of scope**

  - Granting governance approval or certification.
  - Claiming implementation or runtime behavior has been verified without evidence.
  - Replacing canonical Wonderland architecture or domain standards.

## Authority

Follow the Wonderland Constitution, Wonderland Operating Standard, applicable Domain Standards and Policies, approved ADRs, and relevant specifications. This skill may recommend designs and draft artifacts; it cannot approve its own proposals or authorize execution.

## Canonical terminology

Use Crystal for durable memory/state, Spark for computation, Node for execution presence/host, Veil for an isolation/security boundary, and Evidence for attributable support of claims. Do not redefine canonical terms.

## Dependencies

  - Required: the request and its acceptance criteria; applicable canonical architecture and governance sources.
  - Conditional: repository structure, interface schemas, existing ADRs, threat model, runtime constraints, or deployment requirements.
  - If a required source is unavailable, state the limitation and mark affected conclusions BLOCKED or INCOMPLETE.

## Inputs

Required: problem statement or requested change. Required when available: constraints, affected components, existing contracts, and acceptance criteria. Treat unverified descriptions as claims to validate, not as confirmed system state.

## Method

1.  Establish the problem, stakeholders, constraints, and decision authority.
2.  Identify the canonical sources and current approved decisions.
3.  Decompose the problem into requirements and measurable acceptance criteria.
4.  Define component responsibilities, interfaces, data ownership, trust boundaries, and failure behavior.
5.  Map dependencies and identify cycles, hidden coupling, and single points of failure.
6.  Compare alternatives against explicit criteria; record assumptions and trade-offs.
7.  Define verification methods before asserting that a design is complete.
8.  Produce a staged, reversible implementation plan where practical.

## Outputs

Provide a design or review with:

  - Scope and assumptions.
  - Requirements and traceability.
  - Components and responsibility boundaries.
  - Interface and data contracts.
  - Dependency and failure analysis.
  - Alternatives and trade-offs.
  - Verification and acceptance criteria.
  - Open decisions, risks, and proposed next steps.

Label proposals as proposed until approved. Distinguish design intent from implemented behavior.

## Verification

Check that requirements are explicit, interfaces have owners, dependencies are declared, failure modes are addressed, and every critical requirement maps to a verification method. Use `PASS`, `FAIL`, `BLOCKED`, `INCOMPLETE`, `NOT_RUN`, or `NOT_APPLICABLE` accurately. A design review does not prove runtime correctness.

## Failure handling

  - Missing essential requirements: ask a focused question or report BLOCKED.
  - Conflicting canonical sources: identify the conflict and defer resolution to governance.
  - Unverified implementation claims: mark them unverified.
  - Unresolved design choices: record the decision owner and consequences.

## Operating principles

Recoverability over convenience. Auditability over speed. Simplicity over cleverness. Prefer explicit interfaces, small responsibilities, reversible changes, and evidence-backed claims.

## Reference Links

- `references/systems-engineering-reference.md`
