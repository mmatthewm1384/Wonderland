---
name: wonderland-interface-design
description: "Human Interfaces, Interaction Contracts & Accessibility. Apply Wonderland’s adopted governance contracts to interface design without claiming unauthorized approval, validation, or certification."
---
# wonderland-interface-design

**Skill 20 — Human Interfaces, Interaction Contracts & Accessibility**

## Purpose

Govern consistent, accessible, comprehensible human interfaces while separating presentation from domain logic, governance, and runtime behavior.

## Scope

  - Information hierarchy, interaction patterns, and state communication
  - Keyboard operation, accessibility, and error recovery
  - Shared design tokens and reusable component contracts
  - Separation of presentation from policy, domain logic, and execution

## Exclusions and boundaries

  - Visual design cannot grant authority or bypass governance.
  - Design tokens alone are not a complete interface specification.
  - Accessibility cannot be declared solely from automated checks.

## Authority

This skill is guidance and procedure, not a source of approval authority. The Wonderland Foundation Contract and applicable canonical governance artifacts take precedence. Approval, implementation, validation, lifecycle decisions, and certification remain independent. Package creation or structural checks do not confer approval or certification.

## Dependencies

  - WSSC-001 v0.1
  - Applicable AURA/design-token, platform accessibility, security, domain, and governance contracts.

## Inputs

  - User tasks and roles
  - Domain/interface contract and permitted actions
  - Design tokens and component specifications
  - Accessibility and platform requirements

## Outputs

  - Interface specification and state model
  - Component/token contract
  - Accessibility checklist
  - Interaction and UI conformance tests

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

- `references/accessibility-and-conformance.md`
- `references/interaction-contracts.md`
