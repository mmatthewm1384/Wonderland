# Persistence, Snapshots & Recovery

Define durability guarantees, commit boundaries, atomicity, consistency assumptions, snapshot identity, retention, and deletion semantics. Record snapshot lineage and exact source state. A successful write call is not proof of durability unless the storage contract guarantees it.

Restoration tests should include clean restore, interrupted restore, corrupt object, missing dependency, digest mismatch, stale snapshot, and post-restore consistency checks. Verify restored bytes/identities and application-level invariants independently. Preserve failure evidence; process exit status alone is insufficient.

## Verification checklist
- Digest changes when protected bytes change.
- Canonicalization test vectors are deterministic.
- Provenance cannot be rebound to a different subject unnoticed.
- Corruption and missing-object cases fail visibly.
- Snapshot restore verifies integrity and declared consistency invariants.
