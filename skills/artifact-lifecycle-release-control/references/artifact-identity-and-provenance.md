# Artifact Identity and Provenance

## Artifact record
Record artifact ID, type, version, source revision, build recipe, toolchain versions, dependency lock references, output digest, creation time, producer identity, and provenance evidence.

## Identity and immutability
Use content digests to identify exact bytes. Do not reuse a version label for different content. Corrections create a new version with a supersession relationship; they do not rewrite historical provenance.

## PRISM alignment
Treat PRISM as a governed, lifecycle-aware artifact concept. An artifact's existence, digest, or successful build does not imply acceptance, release approval, or certification.

## Provenance chain
Link source inputs, build process, verification results, approvals, release record, deployment references, and subsequent retirement or revocation. Preserve evidence references and timestamps.

## Supply-chain concerns
Record origin and integrity of dependencies, build tools, base images, and signing identities. Flag unknown or unverifiable inputs rather than silently trusting them.
