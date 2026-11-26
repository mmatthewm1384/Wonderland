# Release, Promotion, Rollback and Retirement

## Lifecycle model
Define states appropriate to the artifact, such as draft, proposed, built, verified, approved, released, deprecated, revoked, and retired. These are example labels; map them to the authoritative lifecycle vocabulary before use.

Do not collapse built, verified, approved, released, or certified into one status.

## Promotion gates
Specify required tests, security checks, provenance completeness, compatibility review, approval authority, target environment, and evidence retention. A gate result is an evaluation outcome, not an approval unless the authority explicitly defines it as such.

## Rollback
Identify a retained known artifact, compatibility constraints, state/data migration implications, trigger authority, execution procedure, verification, and recovery from rollback failure. Preserve the failed release and its evidence for analysis.

## Retirement and revocation
Define consumer impact, dependency discovery, notice, replacement path, data retention, credential or signature revocation where relevant, and proof of removal or quarantine.

## Release record
Capture artifact digest, source revision, environment, operator or automation identity, decision reference, timestamps, verification results, and rollback target.
