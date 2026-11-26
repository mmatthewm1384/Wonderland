---
name: wonderland-evidence
description: "Design, collect, and evaluate verification evidence and provenance for Wonderland changes."
---
# Wonderland Evidence

Use this skill whenever a claim of correctness, integrity, certification, completion, or operational status must be substantiated.

## Core rule

Evidence records observations; it does not grant authority by itself. Distinguish intended checks, executed checks, raw results, interpreted conclusions, and accepted certification.

## Evidence requirements

Where relevant, capture:

  - Unique evidence identifier and schema/version
  - Claim or requirement being verified
  - Target identity and environment
  - Tool, command, procedure, and version
  - Timestamp and execution context
  - Inputs, preconditions, and relevant configuration
  - Raw outcome, exit status, and logs or artifact references
  - Integrity digest and provenance
  - Expected result versus observed result
  - PASS/FAIL/INCONCLUSIVE status and reason
  - Reviewer or independent verifier
  - Limitations, exceptions, and links to related evidence

## Verification discipline

  - Never convert missing evidence into PASS.
  - Never report a planned test as executed.
  - Treat unavailable, ambiguous, stale, or mismatched evidence as inconclusive or failed according to the governing contract.
  - Verify artifacts independently where practical.
  - Bind evidence to the exact target, version, and claim.
  - Preserve reproducibility and chain of custody.
  - Separate artifact acceptance from teardown, cleanup, or lifecycle certification.
  - Make negative tests and tamper checks explicit when integrity or security is claimed.

## Workflow

1.  Express the claim as a falsifiable requirement.
2.  Define acceptance criteria and failure conditions before testing.
3.  Execute the check against a known target.
4.  Capture raw outputs and context.
5.  Verify integrity and target binding.
6.  Evaluate results without overstating them.
7.  Store evidence in the governed location and link it to the decision or artifact.
## Purpose & Scope

- Substantiate claims with reproducible observations, integrity digests, and clear provenance across planned, executed, passed, failed, blocked, and certified states.

## Boundaries & Exclusions

- Evidence records observations; it does not confer authority or approval on its own.

## Reference Links

- `references/evidence-reference.md`
