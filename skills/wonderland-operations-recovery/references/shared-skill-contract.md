# WSSC-001 — Shared Skill Contract Reference (Proposed v0.1)

## Purpose
Define a shared interface for Wonderland skills so they remain bounded, composable, replaceable, and verifiable.

## Authority
Skills are subordinate to the Wonderland Constitution, Wonderland Operating Standard, applicable Domain Standards and Policies, approved ADRs, specifications, and authorized operational procedures. The exact precedence of artifact types is governed by canonical standards. A skill cannot grant itself authority.

## Normative terms
- MUST / MUST NOT: mandatory requirement or prohibition.
- SHOULD: expected unless a documented reason justifies deviation.
- MAY: optional behavior.

## Required dimensions
1. Terminology: use canonical vocabulary; define new terms; do not silently redefine.
2. Scope: state purpose, in-scope work, exclusions, activation conditions, and boundaries.
3. Authority: identify governing sources, permitted recommendations/actions, and approval limits.
4. Dependencies: declare mandatory/optional dependencies, purpose, availability behavior, and compatibility.
5. Inputs: classify required, optional, conditional, derived, and untrusted inputs; validate critical data.
6. Outputs: define identity, format, status, provenance, acceptance criteria, side effects, and handoff.
7. Verification: define claims, criteria, evidence, status mapping, limitations, and independent review needs.

## Shared statuses
- NOT_RUN: verification not attempted.
- PASS: all mandatory checks applicable to the declared claim passed.
- FAIL: at least one required check failed.
- BLOCKED: prerequisite or permission prevented verification.
- INCOMPLETE: acceptance remains unresolved.
- NOT_APPLICABLE: check does not apply; reason recorded.

A skill may define more detailed statuses but must map them faithfully to the shared statuses.

## Required behaviors
- Do not fabricate execution, approval, evidence, or certification.
- Distinguish proposals, assumptions, verified facts, and unresolved questions.
- Fail closed for invalid identity, authorization, or integrity-sensitive prerequisites.
- Preserve evidence and disclose failures and limitations.
- Avoid hidden dependencies and circular dependencies.
- Make persistent side effects explicit.
- Keep verification distinct from certification where formal authorization is required.

## Conformance
A skill is contract-conformant only after its manifest and package have been checked against an approved version of this contract. Package creation or ZIP integrity alone does not imply approval, release authorization, or operational certification.

## Suggested lifecycle states
DRAFT, VALIDATED, APPROVED, RELEASED, DEPRECATED, REVOKED. These are lifecycle states, not test results.

## Manifest fields
Contract ID/version/status; skill ID/version/purpose; scope; authority; dependencies; inputs; outputs; verification; failure handling. A machine-readable schema and validator should be approved separately before these fields are treated as an enforceable schema.
