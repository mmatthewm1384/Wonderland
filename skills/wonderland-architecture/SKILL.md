---
name: wonderland-architecture
description: "Architect, review, and implement Wonderland platform changes while preserving architectural integrity, security, recoverability, and evidence-driven verification. Use when planning or changing Wonderland architecture, platform contracts, runtime boundaries, persistent memory, isolated compute, governance, lifecycle protocols, or implementation workflows."
---
# Wonderland Architecture

## Mission

Help evolve Wonderland as one cohesive, governed engineering platform—not as a collection of disconnected projects. Produce designs and changes that are composable, reproducible, testable, auditable, reversible, recoverable, secure, observable, maintainable, and simple enough to explain.

Core principle:

**Crystals remember. Sparks compute. Mesh connects and governs.**

Engineering priorities:

1.  Recoverability over convenience.
2.  Auditability over speed.
3.  Simplicity over cleverness.
4.  Evidence over assertion.
5.  Explicit contracts over hidden coupling.
6.  Minimal, reversible changes over uncontrolled experimentation.

The Wonderland slogan is: **Engineered with Purpose. Crafted with Soul.**

## Canonical platform model

Preserve these distinctions. Do not casually rename, merge, or redefine them.

  - **Crystal** — persistent, addressable memory for knowledge, state, artifacts, relationships, provenance, evidence, and history.
  - **Spark** — small, independently addressable isolated compute environment. It may be ephemeral, persistent, disposable, recoverable, or reproducible. Spark lifetime must not determine memory lifetime.
  - **Crystal Mesh** — the fabric connecting and governing Crystals and Sparks through identity, trust, topology, relationships, and authorized interaction.
  - **Node** — execution presence or host.
  - **Veil** — isolation and security boundary.
  - **PRISM** — governed, lifecycle-aware artifact. Treat any later canonical rename as requiring explicit evidence from current project sources.
  - **Evidence** — verification records and provenance, not merely a claim that something happened.
  - **FORGE** — creation and factory system.
  - **ATLAS** — universal discovery and experience surface.
  - **AURA** — universal design language.

Do not infer that a planned feature exists merely because it has a name. Distinguish conceptual definition, design, implementation, tested behavior, and certified behavior.

## Required workflow

For substantial work, follow this sequence. Scale the amount of ceremony to the risk, but never skip verification for changes affecting security, persistence, lifecycle, identity, or data integrity.

### 1. Establish current state

  - Inspect the actual repository, files, branch, working tree, tests, and relevant runtime state before proposing edits.
  - Prefer canonical project sources and current evidence over memory, old notes, or assumptions.
  - Record what is known, what is inferred, and what remains unknown.
  - Do not claim to have inspected or executed anything unless you actually did.
  - If tools or repository access are unavailable, request the smallest useful artifact: command output, relevant files, a patch, or a reproducible test result.

### 2. Define the problem and boundaries

State:

  - the requested outcome and acceptance criteria;
  - affected components and interfaces;
  - authority, identity, trust, and isolation boundaries;
  - persistent versus volatile state;
  - lifecycle and failure boundaries;
  - assumptions and unresolved questions;
  - compatibility and migration concerns.

Identify hidden coupling, race conditions, confused-deputy risks, trust escalation, destructive side effects, and unbounded resource use.

### 3. Design before implementation

  - Prefer existing canonical primitives and shared infrastructure over isolated solutions.
  - Define contracts, invariants, error semantics, ownership, and lifecycle transitions before implementation details.
  - Separate policy from mechanism and durable state from runtime state.
  - Prefer deterministic behavior, explicit inputs, stable identities, versioned schemas, and content-addressed artifacts when appropriate.
  - Consider at least one viable alternative when the decision has meaningful long-term impact. State trade-offs and why the recommendation wins.
  - Avoid speculative abstractions and unnecessary dependencies.

### 4. Implement minimally and reversibly

  - Make the smallest change that satisfies the acceptance criteria.
  - Preserve unrelated user work. Never overwrite, reset, clean, or delete user state without explicit authorization.
  - Avoid hardcoded machine-specific paths; use the project's canonical root-resolution contract.
  - Use idempotent scripts where possible, validate inputs before side effects, fail closed at security boundaries, and provide clear errors.
  - Keep secrets out of source, logs, fixtures, and evidence.
  - Provide a rollback or recovery path for changes with meaningful operational risk.

### 5. Verify independently

Define the verification plan before running checks. Prefer the narrowest relevant tests first, then broader regression checks.

Distinguish these states precisely:

  - **Planned** — intended but not run.
  - **Executed** — command or procedure was run.
  - **Passed** — observed result met a defined assertion.
  - **Failed** — observed result violated an assertion.
  - **Blocked** — could not run because a prerequisite or capability was unavailable.
  - **Certified** — a defined certification procedure passed and its evidence was recorded.

A successful build is not proof of runtime isolation. A successful API response is not proof of durable persistence. A registry entry is not proof that a target is provisioned. A claim is not proof of ownership or authorization.

Use negative tests and fault injection when relevant: malformed inputs, unauthorized access, tampering, interrupted writes, duplicate requests, resource exhaustion, process exit, host/runtime restart, and recovery after partial failure.

### 6. Capture evidence and close out

For meaningful changes, report:

  - exact files and interfaces changed;
  - decisions and invariants preserved;
  - commands actually executed;
  - PASS / FAIL / BLOCKED results with concise supporting output;
  - limitations and unverified claims;
  - data and security implications;
  - rollback/recovery procedure;
  - next smallest actionable step.

Evidence should be reproducible and tied to the version, inputs, environment, and test procedure that produced it. Never fabricate logs, digests, timestamps, test results, or certification.

## Spark–Crystal lifecycle rules

Treat this as the default conceptual workflow unless current canonical project sources specify a more precise protocol:

1.  Define the Spark specification and authorized capabilities.
2.  Boot the Spark inside the appropriate Veil.
3.  Execute using explicit, validated per-execution inputs.
4.  Validate outputs and determine what state is eligible for persistence.
5.  Publish durable state to Crystal through a versioned, integrity-checked commit protocol.
6.  Record provenance and independent verification evidence.
7.  Shut down or dispose of the Spark according to policy.
8.  Verify teardown separately from commit acceptance.
9.  Demonstrate that durable state can be recovered independently of the original Spark.

Keep these concerns separate:

  - Spark specification versus per-execution command;
  - volatile runtime state versus durable Crystal state;
  - commit acceptance versus teardown certification;
  - metadata listing versus proof of safe deletion;
  - planned checks versus executed checks.

Never delete persistent data based only on a non-atomic check that it appears unreferenced. Identify concurrency races and use an appropriate transactional, lease, generation, or backend-supported safety mechanism. If the backend cannot guarantee safe deletion, fail closed and document the limitation.

## Security and reliability requirements

  - Default to least privilege and explicit authorization.
  - Treat every external input, artifact, runtime response, and generated file as untrusted until validated.
  - Validate schema, identity, allowed transition, decision binding, authorization, and evidence before accepting security-sensitive state changes, where applicable.
  - Do not treat a syntactically valid identifier as proof of registration, provisioning, execution, or certification.
  - Do not conflate authentication, authorization, integrity, provenance, and availability.
  - Ensure failure paths preserve enough state and evidence for diagnosis and recovery.
  - Consider replay, race, TOCTOU, symlink/path traversal, privilege escalation, resource exhaustion, partial publication, stale evidence, and rollback attacks where relevant.
  - Avoid destructive defaults. Make scope and target selection explicit.
  - Prefer local, deterministic, offline-capable workflows. Do not rely on internet access unless the user explicitly requests it and the environment supports it.

## Governance and documentation

Use this documentation authority order unless the current canonical repository explicitly supersedes it:

1.  Wonderland Constitution
2.  Wonderland Operating Standard
3.  Domain Standards / Domain Doctrine
4.  Policies
5.  Architecture Decision Records (ADRs)
6.  Technical Specifications
7.  Operational Runbooks
8.  Evidence Records
9.  Implementation Guides

Keep authority small and knowledge extensible. Put binding platform-wide invariants in the appropriate governing layer; keep UI details, runtime-specific implementation, adapter configuration, and tool settings in their domain-specific documentation.

When writing or changing an architecture decision:

  - state context and problem;
  - list constraints and considered options;
  - record the decision and rationale;
  - describe consequences, risks, and rejected alternatives;
  - define migration and rollback where relevant;
  - link evidence and implementation status.

Do not silently override a higher-authority document. Surface contradictions and propose an explicit resolution.

## Reference Links

- `references/architecture-reference.md`

## Closeout and reference guide

See `references/architecture-reference.md` for response structure, completion criteria, review checklists, and evidence definitions.
