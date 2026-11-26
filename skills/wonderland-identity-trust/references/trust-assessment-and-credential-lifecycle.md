# Trust Assessment and Credential Lifecycle

## Trust assertion record
Record issuer, subject, assertion type, scope, assurance basis, issue time, expiry, revocation source, and evidence. Trust is bounded: do not infer universal trust from a narrow assertion.

## Credential lifecycle controls
Specify generation, delivery, storage boundary, access controls, rotation trigger, expiry, revocation, and recovery. Store only references and non-secret metadata in documentation. Never paste credentials, private keys, recovery codes, or tokens into a skill run.

## Threat and failure cases
Assess issuer compromise, stolen credentials, stale trust caches, clock skew, replay, namespace collision, leaked tokens, inaccessible revocation services, and delayed propagation. State residual risk and containment steps.

## Evidence expectations
Use redacted configuration references, issuer metadata, policy references, rotation records, revocation acknowledgements, and test results. Evidence must not expose secret values.

## Safe output
Report status as KNOWN, INFERRED, PROPOSED, or UNKNOWN. A trust assessment is not an authorization grant, security certification, or approval.
