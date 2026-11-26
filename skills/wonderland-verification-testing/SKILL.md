---
name: wonderland-verification-testing
description: "Build traceable, reproducible Wonderland verification plans and test suites, and distinguish executed results from plans, interpretation, and certification."
---

# Wonderland Verification & Testing

## Purpose

Establish whether defined requirements and claims are supported by observable, reproducible checks. Prevent planned tests, assumptions, or command issuance from being misreported as successful verification.

## Scope

**In scope**

  - Requirements-to-test traceability.
  - Unit, integration, conformance, regression, negative, adversarial, and recovery testing.
  - Test fixtures, reproducibility, result interpretation, and evidence records.
  - Failure-path and fail-closed behavior.
  - Separation of verification from certification.

**Out of scope**

  - Approving requirements on behalf of governance.
  - Treating test coverage percentage as proof of correctness.
  - Certifying a system without the required authority and evidence.

## Authority

Follow canonical requirements, approved specifications, domain policies, and WSSC-001. If a requirement is ambiguous or conflicts with a higher-authority source, record the issue rather than silently selecting an interpretation.

## Canonical terminology

A test plan describes intended checks. A test execution records checks actually run. Verification evaluates results against criteria. Certification is an authorized acceptance decision and may require evidence beyond tests.

## Dependencies

  - Required: requirement or claim under test, acceptance criteria, and target/version identity.
  - Conditional: test harness, fixtures, environment, schemas, expected outputs, threat model, and prior regression suite.
  - Do not infer missing expected results from observed behavior alone.

## Inputs

Requirement identifiers, specifications, source revision, target configuration, test data, preconditions, expected outcomes, and applicable safety constraints. Identify whether the environment is simulated, mocked, staging, or production.

## Method

1.  Translate each requirement into an observable claim and acceptance criterion.
2.  Select a test level and identify its limits.
3.  Define preconditions, setup, test stimulus, expected result, cleanup, and evidence.
4.  Include negative cases and boundary conditions where relevant.
5.  Execute checks only in an authorized environment.
6.  Capture actual commands or test identifiers, versions, outputs, and exit status.
7.  Compare observed behavior with expected results; do not alter expected results after a failure merely to obtain a pass.
8.  Investigate failures and distinguish product defects from test-harness or environment failures.
9.  Report coverage gaps, skipped tests, flaky results, and residual uncertainty.

## Outputs

Provide a traceability matrix, test plan, test suite, execution report, defect report, or evidence package. Identify the tested artifact/version, environment, checks run and skipped, results, failure details, and limitations.

## Verification

Use the shared status vocabulary accurately. `PASS` means all mandatory checks within the stated scope passed; `FAIL` means a required check failed; `BLOCKED` means prerequisites prevented execution; `INCOMPLETE` means acceptance remains unresolved. A plan or test file alone is not execution evidence. An independent verifier may be required for high-assurance claims.

## Failure handling

Preserve failure evidence. Do not suppress errors, skip mandatory checks silently, or convert timeouts into passes. If the harness is defective, report the verification as blocked or inconclusive as appropriate and separate harness validity from system behavior.

## Operating principles

Tests should be repeatable, attributable, bounded, and aligned with requirements. Report what was actually checked, not what was intended or assumed.

## Reference Links

- `references/verification-testing-reference.md`
