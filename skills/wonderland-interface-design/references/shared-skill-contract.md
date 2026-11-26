# Wonderland Shared Skill Contract (WSSC-001 v0.1)

**Status:** Draft reference. Inclusion in a ZIP is not approval, validation, lifecycle acceptance, or certification.

## Identity and purpose
Each skill declares a stable name, version, purpose, scope, exclusions, authority boundary, dependencies, inputs, outputs, verification criteria, evidence expectations, and failure handling.

## Authority and governance
The Wonderland Foundation Contract and applicable canonical governance artifacts take precedence. A skill provides guidance; it does not grant authority or silently amend governance. Approval, implementation, validation, lifecycle status, and certification are independent decisions/states. Package generation, hashing, or structural checks do not confer approval, validation, acceptance, or certification. Certification requires explicit requirements, an authorized decision, and evidence.

## Dependencies and interfaces
Dependencies are explicit. Missing/incompatible dependencies are surfaced, not silently assumed. Inputs/outputs document formats, required fields, identity semantics, and failure conditions. Cross-domain dependencies use documented interfaces rather than hidden coupling.

## Verification and evidence
Verification criteria are testable and state expected PASS/FAIL outcomes. Evidence should identify subject/version/digest, method, environment, timestamp, result, and limitations. Evidence is distinct from claims and must not be fabricated. Failed or incomplete checks remain visible.

## Change, lifecycle, and recovery
Changes are traceable and proportionate to risk. Document baselines, compatibility, rollback/recovery, retention, and post-change checks where relevant. Compute lifecycle must not determine persistent memory lifecycle. Avoid irreversible operations without explicit authorization and recovery planning.

## Security, privacy, and failure behavior
Apply least privilege, explicit trust boundaries, safe defaults, and fail-closed behavior where ambiguity could cause unauthorized or destructive outcomes. Minimize sensitive telemetry and redact secrets. Document degraded modes, timeouts, retries, exhaustion, corruption, and recovery as relevant.

## Package layout
Each package contains root `SKILL.md`, `README.md`, `references/shared-skill-contract.md`, and domain references under `references/`.

## Validation criteria
Structural validation checks required files, ZIP integrity, and path traversal. Content validation checks scope, exclusions, dependencies, inputs/outputs, verification, evidence, and failure handling. Domain validation requires appropriate executable or reviewable checks. These are separate from governance approval and certification.

## Status vocabulary
Use explicit states such as `DRAFT`, `PENDING_APPROVAL`, `VALIDATION_PENDING`, `PASS`, `FAIL`, `CERTIFICATION_REQUIRED`, `CERTIFIED`, and `NOT_APPLICABLE` only when meanings and decision authority are defined. Do not infer one state from another.

## Simplicity and interoperability
Prefer small composable contracts, explicit schemas, reproducible procedures, and portable tooling. Avoid unnecessary duplication, hidden global state, implicit authority, and undocumented runtime assumptions.
