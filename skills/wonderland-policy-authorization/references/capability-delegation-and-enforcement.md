# Capability, Delegation and Enforcement

## Capability definition
A capability is a bounded authority to perform a defined action on a defined target under stated conditions. Document issuer, holder, action, target, scope, constraints, expiry, revocation mechanism, and evidence.

## Delegation
Delegation must be explicitly permitted by authoritative policy. Bound depth, scope, duration, target set, and onward delegation. Preserve the chain of authority and provide revocation propagation.

## Enforcement points
Identify where the decision is evaluated and enforced. Distinguish policy decision point, policy enforcement point, policy information source, and audit sink where applicable. Avoid relying on client-side presentation as the sole enforcement boundary.

## Negative tests
Test unauthorized principal, wrong target, wrong action, expired capability, revoked capability, missing context, stale policy, conflicting policy, and unavailable authorization service.

## Safety rule
A skill may analyze or specify authorization. It cannot grant itself, a user, a service, or another agent new authority.
