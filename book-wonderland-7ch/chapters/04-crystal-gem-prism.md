---
title: "Merkle-DAG Ledgers, TTLs & Sovereign Vaults"
chapter: 4
part: "Part IV: Storage, TTLs & Lineage"
status: revising
target_words: 2500
word_count: 2352
tags:
  - book/wonderland-7ch
  - book/chapter
---

# Chapter 04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults

![Chapter 04 — Merkle-DAG Ledgers, TTLs, and Sovereign Vaults: Content-Addressed Lineage and Ephemeral Lifecycle Rules](../assets/diagram-04-merkle-dag-and-ttls.png)


## Working Thesis

Zero-daemon systems preserve durable truth and auditable history without
background sync brokers or unbounded state sprawl by combining
content-addressed SHA-256 and BLAKE3 Merkle-DAG ledgers, explicit
time-to-live (TTL) lifecycles with default expiration prompts, and
sovereign vaults—such as encrypted APFS .sparsebundle containers and
partitioned external SSDs. Every durable record is verifiable by digest
and lineage, while ephemeral artifacts expire predictably instead of
accumulating silently.

## Current State & Constraints

- **Storage & Cryptographic Primitives (KNOWN):** Content-addressed
  storage and Merkle-DAG lineage using SHA-256 and BLAKE3 digests,
  paired with encrypted APFS .sparsebundle vaults, volatile RAM disks
  for scratch workloads, and partitioned external 1TB SSDs (such as
  Samsung T7 and SanDisk Extreme).

- **Lifecycle & Ephemerality Policy (KNOWN):** Ephemeral artifacts are
  governed by explicit expiration windows (including a default
  1440-minute TTL prompt where none is selected, and explicit completion
  prompts rather than silent background expiration).

- **Boundary Conditions (KNOWN):** Content addressing proves integrity
  and lineage, not confidentiality or access control by itself;
  sensitive data requires explicit encryption at rest, key hygiene, and
  well-defined mount/unmount boundaries across internal and external
  drives.

- **Measured Hashing (`KNOWN`) & Full-Corpus BLAKE3 (`UNKNOWN`):** Corpus SHA-256 (`sha256_corpus_500x` on `2026-12-05`, `manuscript_corpus_sha256` and `merkle_dag_corpus_lineage` on `2026-12-14`) and `1024.0 MB` `native_blake3_throughput` (`2754.06 MB/s` in `371.815 ms` on `2026-12-15T212313Z`) are `KNOWN`; full-corpus chunked `b3sum` across `16,545` files (`17,081,591,662` bytes / `16,290.275 MiB`) is `KNOWN` (`13,655.977 ms`, `1,192.9 MiB/s` / `1,250.85 MB/s`, run `blake3_chunked_20261215_175326`).
  Merkle-DAG verification timings, and external SSD read/write profiles
  across large artifact sets on M4 hardware remain to be recorded in
  dedicated benchmark notes.


### Content Addressing and Merkle-DAG Lineage

Mutable file paths and background sync daemons make it hard to know
whether a record is intact, altered, or descended from a specific prior
state. A **content-addressed store (CAS)** flips the identity model: an
artifact's address is derived from its cryptographic digest rather than
a mutable filename or an always-on registry daemon.

When records reference parent digests in a **Merkle directed acyclic
graph (Merkle-DAG)**:

- **Tamper evidence is structural:** Modifying a payload changes its
  digest, breaking digest verification for the item and any downstream
  node whose parent hash depends on it.

- **Lineage is explicit:** Every state transition or derived artifact
  records its parent digest(s), allowing you to trace how a result was
  produced without relying on an external service's mutable log.

- **Dual-digest discipline (SHA-256 and BLAKE3):** Pairing SHA-256 and
  BLAKE3 lets you align with broad cryptographic standards while taking
  advantage of fast hashing where high-volume local integrity checks
  matter.

**BLAKE3 Modes vs. NIST FIPS 180-4 SHA-256 Trade-Offs:** Content-addressed addressing and Merkle-DAG verification can pair or compare **BLAKE3** with **NIST FIPS 180-4 SHA-256** depending on whether throughput, domain separation, or formal standards compliance takes priority. BLAKE3 is built around a unified tree-hashing structure that supports **unkeyed hashing**, **keyed hashing** (MAC/PRF mode), **key derivation (KDF)** with context-string domain separation, and **extendable output (XOF)** arbitrary-length streams, while enabling SIMD/parallel tree evaluation for high-throughput local CAS and Merkle verification. **SHA-256** (FIPS 180-4) remains the standard choice where external compliance, interoperability, or hardware-accelerated cryptographic instructions are required, though mixing or migrating digest algorithms across a ledger requires explicit algorithm tagging and digest-chain migration rules rather than silent re-hashing.

### Pairing Ephemeral TTLs with Durable Ledgers

Not everything produced during engineering or experimentation deserves
permanent retention. Scratch outputs, intermediate build artifacts, and
temporary working notes can bloat storage and obscure authoritative
records if left to accumulate indefinitely.

At the same time, silently deleting work in the background without
visibility creates a different risk: losing something you intended to
keep. A clean zero-daemon approach treats **bounded ephemerality** as an
explicit policy choice:

1.  **Explicit TTLs Over Silent Hoarding:** Ephemeral items carry a
    defined lifetime—such as a 1440-minute default expiration window—so
    temporary artifacts age out cleanly instead of piling up forever.

2.  **Intentional Lifecycle Transitions:** When a task completes or an
    artifact is created, prompting explicitly for ephemeral status (with
    a sensible default such as 1440 minutes when confirmed) keeps intent
    clear rather than hiding state transitions inside background
    daemons.

3.  **Promotion to Durable Lineage:** When an ephemeral artifact proves
    valuable, promoting it into a durable Merkle-DAG record binds it to
    explicit parent hashes and long-term vault storage.

### Sovereign Vaults and External SSD Topologies

Local-first sovereignty depends on where bytes live, who holds the keys,
and how storage volumes mount and unmount. Rather than outsourcing
storage to an opaque cloud service or keeping background daemons polling
remote state, a sovereign storage layout uses explicit local containers
and physical media:

- **Encrypted APFS .sparsebundle Vaults:** A sparse bundle grows as
  blocks are written and can be encrypted with APFS/Keychain-backed
  credentials, giving you a self-contained, portable encrypted container
  that mounts on demand and detaches cleanly when finished.

- **Volatile RAM Disks for Transient Work:** Short-lived intermediate
  buffers or scratch workspaces that do not need survival across reboots
  or power loss can live in volatile memory or scratch paths so
  transient churn never wears down durable storage or leaves stray files
  behind.

- **Partitioned External SSDs:** Dedicated 1TB external SSDs—such as a
  Samsung T7 or SanDisk Extreme—can separate hot vaults, cold archives,
  and high-throughput scratch/pool partitions with clear volume labels
  and explicit mount/unmount discipline.

### Mount Discipline and Clean Detachment

External volumes and encrypted sparse bundles introduce physical and
logical state boundaries. A zero-daemon workflow treats mounting and
unmounting as deliberate operations:

- **Verify before mutating:** Check volume presence, mount point, and
  digest/ledger integrity using read-only checks before writing or
  compacting data.

- **Avoid background watchers:** Perform sync, verification, or ledger
  updates on explicit command rather than leaving continuous background
  daemons watching external drives across sleep/wake or unplug events.

- **Detach cleanly:** Flush or confirm no open handles remain before
  unmounting or ejecting external SSDs or sparse bundles so filesystems
  stay consistent.

## V4 Deep-Dive Expansion (04)

### Node Addressing, Lineage Chains & Digest Roles

Content-addressed ledgers identify records by cryptographic digest rather than mutable path or sequence number alone. Linking each new entry to its predecessor digest forms a Merkle-DAG where every node attests to both its own payload and its causal lineage.

Key structural properties keep lineage verifiable:

- **Canonical Content Hashing:** Hash normalized record bytes deterministically so identical payloads produce identical digests across runs and machines.
- **Explicit Parent References:** Record parent node digests explicitly so history branches, merges, or gaps are visible rather than hidden.
- **Tamper & Truncation Detection:** Recomputing digests along a chain immediately surfaces bit flips, modified entries, or missing links.

### SHA-256 vs. BLAKE3 Selection Criteria

Choosing between SHA-256 and BLAKE3 depends on the role a digest plays in your system:

- **SHA-256:** Widely standardized across external tooling, compliance workflows, and cross-system verification where universal interoperability and established cryptographic specifications are primary.
- **BLAKE3:** Designed for high-throughput content hashing and tree verification in local pipelines and ledgers where fast hashing speed and Merkle-tree structure are advantageous.

Keep digest algorithm selection explicit in schemas and verification outputs so consumers never guess which hash function produced a recorded value.

### Ephemeral TTLs, 1440-Minute Defaults & Vault Boundaries

Not every artifact deserves permanent retention. Ephemeral records and staging items need bounded lifetimes—such as a 1440-minute (24-hour) default TTL—paired with an explicit choice to expire, clean up, or promote into durable storage.

Separate ephemeral and vault boundaries clearly:

- **Explicit Promotion Over Accidental Retention:** Items expire unless deliberately promoted into durable storage or an audited ledger.
- **Vault & Container Boundaries:** Keep encrypted vault containers (such as APFS `.sparsebundle` vaults) and external storage mounts isolated from unverified scratch directories, with clear mount/unmount and integrity checks before writing or archiving.



## Unique V4 Engineering Notes (04)

### Deterministic Hashing and Lineage Links

Content-addressed nodes link new records to prior digests so any alteration to historical data breaks the chain. Recording explicit parent references makes branches, sequences, and missing links easy to audit.

### Selecting SHA-256 or BLAKE3 for Each Role

SHA-256 suits broad interoperability and standardized verification across tools, while BLAKE3 fits fast local content hashing and Merkle-tree checks. Stating which digest is used on each artifact prevents ambiguity during validation.

### Bounded TTLs and the 1440-Minute Default

Temporary items and scratch entries should carry bounded lifetimes—such as a 1440-minute default TTL—so transient data does not linger forever by accident. Transitioning an item into durable storage should be a conscious, recorded step.

### Vault Containers and Storage Boundaries

Encrypted containers such as APFS `.sparsebundle` vaults and external SSD mounts require clear mount, integrity, and unmount steps. Keeping unverified scratch files out of durable vaults protects long-term records from partial or stray writes.

### Deterministic Hashing and Lineage Links — Pre-Run State & Boundary Checks

Content-addressed nodes link new records to prior digests so any alteration to historical data breaks the chain. Recording explicit parent references makes branches, sequences, and missing links easy to audit. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Selecting SHA-256 or BLAKE3 for Each Role — Pre-Run State & Boundary Checks

SHA-256 suits broad interoperability and standardized verification across tools, while BLAKE3 fits fast local content hashing and Merkle-tree checks. Stating which digest is used on each artifact prevents ambiguity during validation. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Bounded TTLs and the 1440-Minute Default — Pre-Run State & Boundary Checks

Temporary items and scratch entries should carry bounded lifetimes—such as a 1440-minute default TTL—so transient data does not linger forever by accident. Transitioning an item into durable storage should be a conscious, recorded step. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Vault Containers and Storage Boundaries — Pre-Run State & Boundary Checks

Encrypted containers such as APFS `.sparsebundle` vaults and external SSD mounts require clear mount, integrity, and unmount steps. Keeping unverified scratch files out of durable vaults protects long-term records from partial or stray writes. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Deterministic Hashing and Lineage Links — Failure & Recovery Handling

Content-addressed nodes link new records to prior digests so any alteration to historical data breaks the chain. Recording explicit parent references makes branches, sequences, and missing links easy to audit. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Selecting SHA-256 or BLAKE3 for Each Role — Failure & Recovery Handling

SHA-256 suits broad interoperability and standardized verification across tools, while BLAKE3 fits fast local content hashing and Merkle-tree checks. Stating which digest is used on each artifact prevents ambiguity during validation. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Bounded TTLs and the 1440-Minute Default — Failure & Recovery Handling

Temporary items and scratch entries should carry bounded lifetimes—such as a 1440-minute default TTL—so transient data does not linger forever by accident. Transitioning an item into durable storage should be a conscious, recorded step. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Vault Containers and Storage Boundaries — Failure & Recovery Handling

Encrypted containers such as APFS `.sparsebundle` vaults and external SSD mounts require clear mount, integrity, and unmount steps. Keeping unverified scratch files out of durable vaults protects long-term records from partial or stray writes. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Deterministic Hashing and Lineage Links — Post-Run Verification & Cleanup

Content-addressed nodes link new records to prior digests so any alteration to historical data breaks the chain. Recording explicit parent references makes branches, sequences, and missing links easy to audit. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Selecting SHA-256 or BLAKE3 for Each Role — Post-Run Verification & Cleanup

SHA-256 suits broad interoperability and standardized verification across tools, while BLAKE3 fits fast local content hashing and Merkle-tree checks. Stating which digest is used on each artifact prevents ambiguity during validation. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Bounded TTLs and the 1440-Minute Default — Post-Run Verification & Cleanup

Temporary items and scratch entries should carry bounded lifetimes—such as a 1440-minute default TTL—so transient data does not linger forever by accident. Transitioning an item into durable storage should be a conscious, recorded step. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Vault Containers and Storage Boundaries — Post-Run Verification & Cleanup

Encrypted containers such as APFS `.sparsebundle` vaults and external SSD mounts require clear mount, integrity, and unmount steps. Keeping unverified scratch files out of durable vaults protects long-term records from partial or stray writes. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Deterministic Hashing and Lineage Links — Edge-Case & Scale Guardrails

Content-addressed nodes link new records to prior digests so any alteration to historical data breaks the chain. Recording explicit parent references makes branches, sequences, and missing links easy to audit. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Selecting SHA-256 or BLAKE3 for Each Role — Edge-Case & Scale Guardrails

SHA-256 suits broad interoperability and standardized verification across tools, while BLAKE3 fits fast local content hashing and Merkle-tree checks. Stating which digest is used on each artifact prevents ambiguity during validation. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Digest & Lineage Verification:** Run content-addressed digest checks
  (SHA-256 / BLAKE3) and Merkle-DAG parent-link verification on ledger
  entries and stored artifacts; check volume mounts and free capacity
  read-only before running write or compaction commands.

- **Failure Mode — Stale Mount, Interrupted Write, or Digest Mismatch:**
  If an external drive disconnects mid-operation, a .sparsebundle fails
  to detach cleanly, or a digest check fails, halt further writes
  immediately and inspect mount tables, error logs, and parent-child
  hash chains read-only.

- **Rollback / Recovery Path:** Do not overwrite suspect records in
  place; isolate affected artifacts, restore from a verified snapshot,
  backup copy, or valid Merkle-DAG parent state, verify full-chain
  integrity after remounting, and unmount cleanly once recovery is
  confirmed.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] once M4 SHA-256/BLAKE3 and external SSD throughput numbers
  are recorded (`KNOWN` for corpus SHA-256 and `1024.0 MB` `native_blake3_throughput`; full-corpus BLAKE3 remains `UNKNOWN`).

- Cross-reference \[\[chapters/05-verification-and-recovery\|05 —
  Reproducible Verification & Clean Rollback]] for end-to-end
  verification and recovery harnesses.

## Figure Anchors
![wl crystals](../assets/diagrams/wl-crystals.svg)
![fig 04 gem promotion gate](../assets/diagrams/fig-04-gem-promotion-gate.svg)
![fig 04 prism lifecycle](../assets/diagrams/fig-04-prism-lifecycle.svg)
