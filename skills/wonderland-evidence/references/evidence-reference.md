# Evidence Reference

## Result semantics

- **PASS:** all required criteria were observed and satisfied.
- **FAIL:** at least one required criterion was violated.
- **INCONCLUSIVE:** evidence is missing, ambiguous, incomplete, stale, or not bound to the intended target.
- **NOT RUN:** execution has not occurred.

## Provenance and integrity

Use content digests for artifact integrity, stable identifiers for references, and signed attestations where the trust model requires authenticated origin. A digest proves byte identity relative to a known digest; it does not independently prove truth, authorization, or correctness.

## Certification boundary

Certification should identify the exact subject, scope, requirements, evidence set, verifier, validity conditions, and revocation/supersession rules. Do not infer runtime isolation from identifier validation or provisioning alone.
