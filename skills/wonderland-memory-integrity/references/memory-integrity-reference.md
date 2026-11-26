# Memory Integrity Reference

## Integrity layers
1. **Encoding/serialization:** are bytes produced by a defined, versioned procedure?
2. **Content identity:** does the computed digest match the declared digest?
3. **Schema validity:** does the artifact conform to its declared schema?
4. **Lineage validity:** do parent references and sequence rules hold?
5. **Semantic invariants:** does the state satisfy domain rules?
6. **Authorization:** was the transition permitted?
7. **Publication acceptance:** did the canonical protocol accept the staged update?
8. **Recoverability:** can the state be restored and verified from retained material?

Passing one layer does not imply that the others pass.

## Atomic publication pattern
Prepare → validate → stage → verify staged content → publish atomically → read back → record evidence. Define crash behavior and cleanup of abandoned staging objects.

## Required edge cases
Empty and large objects; duplicate commits; conflicting concurrent updates; missing parent; malformed manifest; digest mismatch; truncated data; schema upgrade; interrupted write; interrupted publication; unavailable storage; partial restore; replay from an older snapshot.

## Recovery record
Capture source snapshot/commit, restore target, schema and protocol versions, procedure version, expected invariants, checks executed, observed results, unresolved gaps, and authorized acceptance where required.
