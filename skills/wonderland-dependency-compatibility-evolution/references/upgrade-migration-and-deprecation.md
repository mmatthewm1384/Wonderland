# Upgrade, Migration and Deprecation

## Change assessment
Compare current and target versions; identify breaking changes, removed features, security fixes, behavior changes, platform constraints, transitive changes, and support deadlines. Separate confirmed facts from upstream statements and local inference.

## Migration plan
Define preconditions, staged rollout, data transformation, compatibility window, verification, rollback, and post-migration reconciliation. Preserve original data and a recoverable path when feasible.

## Deprecation
Specify affected consumers, notice period, replacement, compatibility bridge, removal authority, sunset date, and evidence of consumer migration. Do not remove a dependency merely because a replacement exists.

## Verification matrix
Test supported and unsupported versions, boundary cases, mixed-version operation, schema evolution, rollback, and failure during migration. Record exact versions and environment.

## Supply-chain review
Review source authenticity, signatures or checksums where available, provenance, maintainer status, vulnerability advisories, license constraints, and reproducibility. Unknown evidence remains UNKNOWN.
