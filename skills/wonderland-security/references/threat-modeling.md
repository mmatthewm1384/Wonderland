# Threat Modeling

## Minimum model
Record the system and version under review, scope, assets, data flows, trust boundaries, identities, entry points, dependencies, attacker capabilities, assumptions, and out-of-scope areas.

## Threat record
For each threat, capture: identifier; affected asset; threat actor/capability; attack path; preconditions; potential impact; likelihood rationale; existing controls; proposed mitigation; verification method; owner; disposition; evidence reference.

## Review prompts
- Can an untrusted actor cross a trust boundary without explicit authorization?
- Can a lower-privilege component influence a higher-privilege operation?
- What happens when identity, policy, network, storage, or dependency checks fail?
- Can secrets appear in logs, crash reports, command lines, temporary files, or evidence?
- Are recovery and revocation paths defined?

Do not present qualitative ratings as measured probabilities. State assumptions and residual risk explicitly.
