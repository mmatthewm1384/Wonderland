---
title: "Zero-Trust Federation & Offline-First Sync Boundaries"
chapter: 7
part: "Part VI: Boundaries, Federation & Ergonomics"
status: revising
target_words: 2500
word_count: 2119
tags:
  - book/wonderland-7ch
  - book/chapter
---

# Chapter 07 — Zero-Trust Federation & Offline-First Sync Boundaries

![Chapter 07 — Zero-Trust Federation and Offline-First Sync: Ingress Boundaries, Quarantine Gate, and 0600 Vault Promotion](../assets/diagram-07-zero-trust-federation-sync.png)


## Working Thesis

Local-first systems stay resilient and sovereign across machines and
networks when peer federation operates on zero-trust principles,
explicit sync boundaries, and offline-first readiness rather than
always-on background sync daemons or implicit network trust. Every peer
link should enforce explicit identity/access rules, stage incoming or
shared assets cleanly, and allow local work to proceed without requiring
continuous connectivity.

## Current State & Constraints

- **Target Hardware & Network Context (KNOWN):** Apple M4 MacBook Air
  (macOS 27.0) and iPhone 16 Pro (iOS 27.0) using Zsh, local-first
  storage vaults (encrypted APFS .sparsebundle containers and
  partitioned 1TB external SSDs), and peer mesh / P2P synchronization
  tooling.

- **Zero-Daemon & Security Posture (KNOWN):** Avoids persistent
  background services or unverified automatic mutations; treats network
  reachability and peer sync as explicit, auditable boundaries rather
  than ambient background state.

- **Boundary Conditions (KNOWN):** Offline-first operation means local
  reads, drafting, and verifiable ledger operations must continue when
  remote peers or networks are unreachable; synced or shared assets must
  pass through clear boundary checks before mutating sensitive or
  authoritative local state.

- **Measured Mesh Probe (`KNOWN`) vs. Peer Sync Reconciliation (`UNKNOWN`):** Direct `tailscale ping` RTT (`14 ms` from `matthews-macbook-air` `100.88.221.89` to `iphone171` `100.88.17.32` on `2026-12-14`) is `KNOWN`; real-world peer sync transfer speeds and end-to-end Syncthing reconciliation timing remain `UNKNOWN`.
  reconciliation times after extended offline periods, and mesh
  connection overhead across macOS 27.0 and iOS 27.0 devices remain to
  be measured in dedicated runs.


### Why Always-On Sync Is a Boundary Risk

Sync tools and peer networks are indispensable when moving assets or
notes across devices, yet background sync daemons often cross boundaries
quietly while you are not looking. An automatic sync loop running
continuously in the background can propagate half-finished edits,
overwrite local changes unexpectedly, or expose shared paths to wider
network reach than you intended.

In a zero-daemon architecture, sync and federation are **bounded
boundary crossings**, not ambient background chatter:

- **Local-first is the primary truth:** Your local workstation and
  sovereign vaults remain usable offline without waiting on a remote
  coordinator or background daemon.

- **Peer access is least-privilege:** Peers communicate only over
  authenticated, policy-constrained paths—never assuming implicit trust
  from a local subnet or default route.

- **Sync mutations are inspectable:** Shared or replicated assets should
  have clear folder/zone boundaries and verifiable digests rather than
  silently altering critical runtime state.

### Zero-Trust Identity and Policy Boundaries

Zero-trust federation treats every network path and peer endpoint as
untrusted until authenticated and authorized by explicit policy:

1.  **Explicit Peer Identity & ACLs:** Restrict peer connectivity and
    access rules to explicitly defined identities, nodes, or roles
    rather than broad open permissions.

2.  **Scoped Share Zones:** Isolate shared or synchronized asset folders
    (such as a dedicated shared_assets boundary or zone) from core
    system configuration, private keys, and raw scratch directories.

3.  **Quarantined Staging Before Promotion:** Treat incoming or synced
    data as staged input first—verify integrity, paths, and intent
    before promoting anything into authoritative local stores or active
    execution paths.

### Designing for Offline-First Continuity

Networks drop, travel happens without reliable connectivity, and remote
peers go offline. An offline-first design treats disconnection as a
normal operating mode rather than an error condition:

- **Queue or defer sync explicitly:** When a peer is unreachable, local
  work continues against local storage and Merkle-DAG/CAS state;
  synchronization happens when explicitly invoked or when conditions are
  verified—never by hammering retries in a tight background loop.

- **Preserve provenance across reconnection:** Because content-addressed
  digests and Merkle-DAG parent links record what changed and from what
  state, reconnecting peers can compare lineage and detect divergence
  instead of silently clobbering files.

- **Keep vault encryption intact:** Pairing encrypted .sparsebundle
  containers or well-scoped sync zones ensures data at rest remains
  protected even when files move across synced directories or external
  media.

### Reconciling Divergence Without Guesswork

When two devices edit or produce artifacts while disconnected, blind
"last-writer-wins" overwrites can discard real work. A disciplined sync
workflow handles divergence deliberately:

- **Inspect before overwriting:** Compare timestamps, digests, and
  lineage before replacing local files with incoming copies.

- **Keep conflicting versions visible:** Preserve divergent copies or
  staged candidates so you can review and merge intentionally rather
  than losing data silently.

- **Verify post-sync integrity:** After syncing or moving files across
  boundaries, check digests and directory state before treating the
  result as settled.

- **Offline-First Conflict Quarantine vs. Authoritative Vault Promotion:** Keep divergent or untrusted incoming items isolated in a quarantine/staging boundary until inspected, verified against expected digests/lineage, and explicitly promoted into the authoritative vault—preventing unverified or conflicting peer writes from silently overwriting canonical state while still preserving offline progress for deliberate review.

## V4 Deep-Dive Expansion (07)

### Offline-First Staging and Quarantine Invariants

Federation across separate nodes and local stores fails predictably when unverified incoming changes land directly in active, authoritative state. In a zero-daemon architecture, sync runs as an explicit, bounded command rather than an ambient background watcher, and every incoming bundle or peer transfer lands first in a quarantine staging path separated from active working directories and verified vaults.

Treat quarantine as a hard isolation boundary with four non-negotiable invariants:

- **No Direct Mutation of Active State:** Incoming payloads never write directly into active working trees, live configuration manifests, or verified vault ledgers during transport or unpacking.
- **Explicit Provenance & Digest Inspection:** Before any staged item is considered for promotion, inspect its origin identifier, expected digest or lineage parent, and file list so corrupted, truncated, or unexpected paths are caught in isolation.
- **Bounded Ephemeral Lifetime:** Quarantined staging directories carry explicit expiration or cleanup rules so abandoned sync attempts do not accumulate silently on disk.
- **No Implicit Execution or Auto-Trust:** Staged scripts, configuration profiles, or manifests remain inert data until explicitly reviewed and promoted through a deliberate command.

### Conflict Detection and Promotion Rules

When two nodes or offline workstreams modify overlapping paths or records while disconnected, silent last-writer-wins overwrites destroy engineering history and obscure intent. Instead of guessing which side is authoritative during sync, detect divergence explicitly and require intentional promotion into durable state.

Use deterministic conflict handling and promotion rules:

- **Detect Divergence Before Overwrite:** Compare content digests, ancestor/lineage state, and modification metadata across local and incoming items before replacing any file. If both sides diverged or present conflicting content under the same path, flag the collision rather than silently clobbering either copy.
- **Preserve Both Sides During Triage:** Keep local state intact and retain conflicting incoming artifacts inside a clearly named staging or conflict area so both versions can be inspected side by side.
- **Promote Only via Explicit Action:** Promotion from staging into authoritative storage happens only after conflict resolution and digest verification, recording what changed rather than mutating state as a side effect of transfer commands.
- **Keep Unresolved Conflicts Out of Canonical Builds:** Exclude unresolved conflict copies from compiled outputs, release bundles, and verified ledgers until resolved cleanly.

### Peer Boundary Failures & Partition Recovery

Disconnected operation is a normal operating mode, not an error condition. Networks drop mid-transfer, external drives detach or mount read-only, and remote peers become unreachable without warning; a resilient federation workflow treats partial transfers and partitions as routine boundary events.

Handle boundary faults and recovery cleanly:

- **Fail Fast with Clear Exit Boundaries:** When a transport check, peer reachability check, or integrity verification fails, stop the transfer stage cleanly with a clear error and leave prior verified state untouched.
- **Inspect Before Re-Syncing:** After a network partition or interrupted transfer, run read-only checks on local state, staging directories, and target digests first to see what completed cleanly versus what remained partial.
- **Discard Partial Staging Without Touching Source or Vault:** Remove incomplete temporary staging artifacts only after confirming they are isolated from canonical stores and source files, then re-run the explicit sync command once connectivity and preconditions are verified.
- **Verify Post-Recovery State:** After re-running sync and promoting verified items, confirm expected digests, file counts, and zero lingering temporary or orphaned lock artifacts.



## Unique V4 Engineering Notes (07)

### Staging Incoming Sync Data in Quarantine

Incoming bundles and peer transfers should land in a dedicated quarantine staging area before touching active working files or verified vaults. Inspecting digests and file paths in isolation keeps unverified data from polluting live state.

### Surfacing Divergent Edits Instead of Silent Overwrites

When two sides change overlapping items while offline, automatic overwrites can erase real work. Flagging divergence and keeping both versions visible lets you resolve conflicts deliberately before promotion.

### Promoting Verified Items Explicitly

Moving data from staging into authoritative storage happens via an explicit promotion step after integrity and conflict checks pass. Keeping promotion separate from raw transfer makes state changes auditable.

### Recovering Cleanly from Partitions and Dropouts

Dropped connections or unmounted drives during sync should fail fast without corrupting prior verified state. After connectivity returns, inspect staging state first, discard incomplete fragments, and re-run sync cleanly.

### Staging Incoming Sync Data in Quarantine — Pre-Run State & Boundary Checks

Incoming bundles and peer transfers should land in a dedicated quarantine staging area before touching active working files or verified vaults. Inspecting digests and file paths in isolation keeps unverified data from polluting live state. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Surfacing Divergent Edits Instead of Silent Overwrites — Pre-Run State & Boundary Checks

When two sides change overlapping items while offline, automatic overwrites can erase real work. Flagging divergence and keeping both versions visible lets you resolve conflicts deliberately before promotion. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Promoting Verified Items Explicitly — Pre-Run State & Boundary Checks

Moving data from staging into authoritative storage happens via an explicit promotion step after integrity and conflict checks pass. Keeping promotion separate from raw transfer makes state changes auditable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Recovering Cleanly from Partitions and Dropouts — Pre-Run State & Boundary Checks

Dropped connections or unmounted drives during sync should fail fast without corrupting prior verified state. After connectivity returns, inspect staging state first, discard incomplete fragments, and re-run sync cleanly. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Staging Incoming Sync Data in Quarantine — Failure & Recovery Handling

Incoming bundles and peer transfers should land in a dedicated quarantine staging area before touching active working files or verified vaults. Inspecting digests and file paths in isolation keeps unverified data from polluting live state. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Surfacing Divergent Edits Instead of Silent Overwrites — Failure & Recovery Handling

When two sides change overlapping items while offline, automatic overwrites can erase real work. Flagging divergence and keeping both versions visible lets you resolve conflicts deliberately before promotion. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Promoting Verified Items Explicitly — Failure & Recovery Handling

Moving data from staging into authoritative storage happens via an explicit promotion step after integrity and conflict checks pass. Keeping promotion separate from raw transfer makes state changes auditable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Recovering Cleanly from Partitions and Dropouts — Failure & Recovery Handling

Dropped connections or unmounted drives during sync should fail fast without corrupting prior verified state. After connectivity returns, inspect staging state first, discard incomplete fragments, and re-run sync cleanly. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Staging Incoming Sync Data in Quarantine — Post-Run Verification & Cleanup

Incoming bundles and peer transfers should land in a dedicated quarantine staging area before touching active working files or verified vaults. Inspecting digests and file paths in isolation keeps unverified data from polluting live state. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Read-Only Reachability, Mount & Digest Check:** Before and after a
  sync or federation step, inspect peer/network status, directory
  contents, and file digests read-only (ls, digest checks, and read-only
  status commands) without mutating authoritative vaults.

- **Failure Mode — Partial Transfer, Stale Peer State, or Conflicted
  Files:** If a transfer interrupts mid-stream, a peer appears
  stale/unreachable, or divergent copies appear in a shared zone, halt
  automatic promotion into authoritative vaults and inspect staged paths
  read-only.

- **Rollback / Recovery Path:** Leave the last verified local vault or
  .sparsebundle state intact, isolate incomplete or conflicting staged
  files in a separate review directory, re-run verification checks, and
  reconcile changes explicitly once confirmed safe.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] (`KNOWN` for `14 ms` Tailscale ping RTT; end-to-end offline/online peer sync timings `UNKNOWN`).

- Cross-reference \[\[chapters/08-secret-hygiene-keychain-profiles\|08 —
  Secret Hygiene, Keychain Isolation & Configuration Profiles]] for
  credential and profile protection across devices.

## Figure Anchors
![wl mesh](../assets/diagrams/wl-mesh.svg)
![fig 06 mesh private sync](../assets/diagrams/fig-06-mesh-private-sync.svg)
![fig 06 mesh failover](../assets/diagrams/fig-06-mesh-failover.svg)
