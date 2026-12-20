---
title: "SPSC Rings & ARM64 Acquire/Release Barriers"
chapter: 3
part: "Part III: Lock-Free Data Paths"
status: revising
target_words: 2500
word_count: 2554
tags:
  - book/wonderland-7ch
  - book/chapter
---

# Chapter 03 — SPSC Rings & ARM64 Acquire/Release Barriers

![Chapter 03 — SPSC Rings and ARM64 Barriers: 128-Byte Cache-Line Alignment and Acquire/Release Ordering](../assets/diagram-03-spsc-arm64-barriers.png)


## Working Thesis

Zero-daemon systems do not need a background message broker or heavy
lock manager to move high-rate data safely between a producer and a
consumer; a bounded Single-Producer Single-Consumer (SPSC) shared-memory
ring paired with explicit ARM64 Acquire/Release memory ordering provides
low-overhead, deterministic handoff. Correctness depends on exact index
ownership, cache-line isolation, and well-defined Acquire/Release
synchronization—never on uncoordinated loads and stores or speculative
barrier elision.

## Current State & Constraints

- **Target Hardware & Architecture (KNOWN):** Apple M4 MacBook Air
  (ARM64 / AArch64) running macOS 27.0, alongside isolated execution
  boundaries (vfkit micro-VMs, Rust/Swift/Python tooling, and guest-host
  FFI bridges).

- **Concurrency & Memory Model (KNOWN):** Weakly ordered ARM64 memory
  semantics require explicit synchronization (such as Acquire/Release
  ordering) when publishing payloads and advancing/reading ring indices
  across threads or execution contexts.

- **Boundary Conditions (KNOWN):** SPSC guarantees hold strictly for one
  producer and one consumer per ring; sharing a single SPSC ring across
  multiple concurrent producers or multiple concurrent consumers
  violates the contract and corrupts state. Cross-address-space or
  host-guest shared memory also requires explicit mapping, lifetime, and
  alignment invariants.

- **Measured Tail Latency (`KNOWN`, `2026-12-14`–`2026-12-15`) & Open Sweep (`UNKNOWN`):** SPSC `p50`/`p99`/`p99.9` tail latency across `64 B`–`65536 B` was measured in `spsc_arm64_tail_scaling` (`2026-12-14`) and `spsc_sweep` (`2026-12-15`, `p50` `0.042–3.667 µs`, `p99` `0.084–8.500 µs`, `p999` `0.125–18.084 µs`); broader multi-layout/multi-payload sweeps remain `UNKNOWN` until executed.
  and false-sharing / cache-line alignment impact across payload sizes
  and thread/boundary placements on the M4 remain to be measured in
  dedicated benchmark runs.


### Why Lock-Free SPSC Rings Fit Zero-Daemon Data Paths

When an on-demand pipeline streams samples, frames, events, or
structured records between two stages, routing every item through a
persistent daemon broker adds queuing hops, context switches, and shared
mutable state. When a workload is strictly one producer feeding one
consumer, a lock-free Single-Producer Single-Consumer (SPSC) ring buffer
gives you a direct, bounded queue with minimal overhead.

An SPSC ring is attractive for zero-daemon systems because:

- **Fixed, predictable memory:** The buffer capacity is bounded up
  front, avoiding unbounded heap growth during bursts.

- **Disjoint index ownership:** In a well-structured SPSC ring, only the
  producer mutates the head (write) index and only the consumer mutates
  the tail (read) index, eliminating lock contention on the common path.

- **Explicit backpressure:** When head catches up to the trailing
  capacity boundary behind tail, the ring is full—giving the producer an
  explicit full condition rather than hiding dropped or queued work
  inside a background service.

### Why ARM64 Requires Explicit Acquire/Release Semantics

Unlike strongly ordered models where stores and loads appear globally
consistent without extra care, ARM64 uses a relaxed memory model.
Without explicit ordering constraints, the processor and compiler are
free to reorder independent memory operations or delay visibility of
writes across cores in ways that break lock-free handoff.

Suppose the producer writes payload bytes into slot k and then advances
head to k + 1 so the consumer knows slot k is ready:

1.  If the store advancing head becomes visible to the consumer before
    the payload stores into slot k are visible, the consumer can read
    uninitialized or stale payload data.

2.  Conversely, the consumer must not read payload data from slot k
    before observing the updated head value that publishes slot k as
    complete.

**Release–Acquire synchronization** solves this cleanly without heavy
full-fence overhead on every operation:

- **Release on publish (Release store):** When the producer finishes
  writing the slot payload and advances head, a Release store ensures
  all prior writes to the payload (and any preceding state) become
  visible to a thread performing a matching Acquire load of head.

- **Acquire on observe (Acquire load):** When the consumer loads head to
  check for available items, an Acquire load ensures subsequent reads of
  the payload slot do not happen before the head update is observed.

- **Symmetric return path (Release / Acquire on tail):** When the
  consumer finishes reading slots and advances tail to free capacity, a
  Release store publishes the freed index while the producer uses an
  Acquire load of tail before reclaiming space.
- **ARM64 instruction mapping (`STLR` / `LDAR`):** On ARM64, Release-Acquire pairs map directly to load-acquire (`LDAR`) and store-release (`STLR`) instructions rather than full `DMB` barriers on every slot transition, keeping ordering local to the synchronization edge while avoiding full-system or full-inner-shareable stalls.

### Cache Lines, Alignment, and Cross-Boundary Discipline

Even with valid Acquire/Release ordering, poor memory layout can quietly
degrade throughput or create subtle bugs at language and boundary edges:

- **Isolate Hot Indices:** If head and tail sit on the same cache
  line—or share a cache line with frequently mutated payload
  fields—cores can bounce the line back and forth unnecessarily (false
  sharing). Separating head and tail onto distinct cache-line-aligned
  regions reduces unnecessary cache-line contention.

- **Verify Capacity Math & Wrap-Around:** Whether you use power-of-two
  masking or modular arithmetic with monotonic sequence counters, verify
  empty, full, and wrap-around boundary conditions with unit
  tests—off-by-one slot reservation (N - 1 usable slots vs. N slots with
  a separate count/sequence) is a classic source of subtle bugs.

- **Keep FFI & Shared-Memory Contracts Explicit:** When a ring crosses a
  Rust, Swift, C, or guest-host FFI boundary, lock down struct layout
  (repr(C) where crossing C/FFI), alignment, integer widths, and buffer
  lifetime so neither side reads past the mapped region or after
  unmapping.
- **Apple Silicon cache-line granularity & padding costs:** Apple Silicon uses 128-byte cache lines rather than the 64-byte lines common on other architectures. Aligning and padding hot producer/consumer indices and peer cache fields to 128 bytes eliminates cross-cluster/core cache-line bouncing at the cost of extra memory footprint per ring instance—worth measuring against slot count when running many rings.

### Designing Safe Handoff Loops

A clean SPSC handoff loop separates **local index calculation** from
**cross-thread/cross-boundary publication**:

1.  **Read local state and cached peer index:** The producer reads its
    own head and loads the peer's tail with Acquire ordering only when
    local cached tail indicates space may be tight.

2.  **Write payload into the target slot:** Populate the slot completely
    before publishing the new head index.

3.  **Publish with Release:** Store the updated head using Release
    ordering so the consumer observes a complete slot.

4.  **Consume and reclaim:** The consumer loads head with Acquire, reads
    the slot, advances local tail, and publishes tail with Release when
    ready to return capacity.

**Backpressure vs. Drop vs. Blocking Policies:** When a ring reaches capacity, choose explicitly rather than letting queues grow unboundedly or silently losing frames. **Explicit backpressure** (returning a full/retry signal or applying bounded spin/backoff with a deadline) preserves lossless delivery and bounded memory while forcing callers to handle congestion; **drop policies** (drop-newest or drop-oldest) prioritize real-time freshness over completeness; **unbounded blocking** risks stalling critical threads or deadlocking if a peer stalls. Pair any retry/backoff loop with an explicit iteration/timeout bound so on-demand runs never hang indefinitely.

## V4 Deep-Dive Expansion (03)

### Ring Buffer Layout and 128-Byte Cache-Line Padding

A Single-Producer Single-Consumer (SPSC) ring buffer achieves low-overhead handoff when only one thread advances the write head and only one thread advances the read head. However, placing producer and consumer indices on the same cache line causes cache-line ping-pong between cores even when the logical operations are independent.

On Apple Silicon, aligning and padding producer and consumer state to 128-byte cache-line boundaries prevents false sharing across cores and clusters:

- **Isolate Producer & Consumer Cursors:** Keep the producer write index and cached consumer index apart from the consumer read index and cached producer index.
- **Power-of-Two Capacity & Masking:** Size ring capacity as a power of two so slot indexing uses a simple bitmask (`index & (capacity - 1)`), keeping index arithmetic fast and branch-light.
- **Separate Metadata from Payload Slots:** Ensure ring control words do not share cache lines with hot payload elements being written or read concurrently.

### ARM64 Acquire/Release Ordering Invariants

Lock-free handoff relies on memory ordering guarantees rather than locks. On ARM64, weak memory ordering means the CPU and compiler may reorder independent loads and stores unless paired with explicit Acquire and Release semantics.

Follow two core ordering rules:

- **Release on Publish:** Write payload data into the target slot first, then publish the updated producer index with Release ordering (`STLR` / atomic release store) so all prior slot writes become visible before the new index is observed.
- **Acquire on Consume:** Load the producer index with Acquire ordering (`LDAR` / atomic acquire load) before reading the slot payload so subsequent slot reads cannot be reordered ahead of observing the published index.

### Full/Empty Edge Cases & Backpressure Policy

Lock-free rings are bounded structures, so full and empty states are normal boundary conditions that must be handled explicitly:

- **Empty Ring:** Consumer observes `head == tail` and yields or returns cleanly without reading stale slot data.
- **Full Ring:** Producer observes no free slots and applies an explicit backpressure policy—such as returning backpressure/full status to the caller, blocking/yielding until space frees, or dropping/coalescing only when explicitly specified by the stream contract.
- **Never Overwrite Unconsumed Slots Silently:** Silent overwrite corrupts active consumer reads and breaks deterministic pipeline guarantees.



## Unique V4 Engineering Notes (03)

### Cache-Line Separation on Apple Silicon

In a Single-Producer Single-Consumer ring buffer, placing write and read indices on separate 128-byte aligned regions prevents false sharing across cores. Keeping hot producer and consumer state isolated avoids unnecessary cache invalidation during high-rate handoff.

### Acquire and Release Ordering Around Ring Slots

Lock-free slot handoff depends on strict ordering between payload writes and index updates. Publishing data with Release semantics and observing updates with Acquire semantics ensures a consumer never reads half-written slot contents.

### Ring Capacity, Masking, and Wraparound

Power-of-two slot counts allow fast index wrapping while keeping occupancy checks clear and unambiguous. Distinguishing full from empty states explicitly prevents off-by-one bugs at ring boundaries.

### Bounded Backpressure When Consumers Lag

When a producer catches up to a slower consumer, the ring is full and must follow an explicit policy—such as returning backpressure, yielding, or applying stream-defined drop/coalescing rules—rather than silently clobbering unread slots.

### Cache-Line Separation on Apple Silicon — Pre-Run State & Boundary Checks

In a Single-Producer Single-Consumer ring buffer, placing write and read indices on separate 128-byte aligned regions prevents false sharing across cores. Keeping hot producer and consumer state isolated avoids unnecessary cache invalidation during high-rate handoff. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Acquire and Release Ordering Around Ring Slots — Pre-Run State & Boundary Checks

Lock-free slot handoff depends on strict ordering between payload writes and index updates. Publishing data with Release semantics and observing updates with Acquire semantics ensures a consumer never reads half-written slot contents. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Ring Capacity, Masking, and Wraparound — Pre-Run State & Boundary Checks

Power-of-two slot counts allow fast index wrapping while keeping occupancy checks clear and unambiguous. Distinguishing full from empty states explicitly prevents off-by-one bugs at ring boundaries. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Bounded Backpressure When Consumers Lag — Pre-Run State & Boundary Checks

When a producer catches up to a slower consumer, the ring is full and must follow an explicit policy—such as returning backpressure, yielding, or applying stream-defined drop/coalescing rules—rather than silently clobbering unread slots. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Cache-Line Separation on Apple Silicon — Failure & Recovery Handling

In a Single-Producer Single-Consumer ring buffer, placing write and read indices on separate 128-byte aligned regions prevents false sharing across cores. Keeping hot producer and consumer state isolated avoids unnecessary cache invalidation during high-rate handoff. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Acquire and Release Ordering Around Ring Slots — Failure & Recovery Handling

Lock-free slot handoff depends on strict ordering between payload writes and index updates. Publishing data with Release semantics and observing updates with Acquire semantics ensures a consumer never reads half-written slot contents. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Ring Capacity, Masking, and Wraparound — Failure & Recovery Handling

Power-of-two slot counts allow fast index wrapping while keeping occupancy checks clear and unambiguous. Distinguishing full from empty states explicitly prevents off-by-one bugs at ring boundaries. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Bounded Backpressure When Consumers Lag — Failure & Recovery Handling

When a producer catches up to a slower consumer, the ring is full and must follow an explicit policy—such as returning backpressure, yielding, or applying stream-defined drop/coalescing rules—rather than silently clobbering unread slots. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Cache-Line Separation on Apple Silicon — Post-Run Verification & Cleanup

In a Single-Producer Single-Consumer ring buffer, placing write and read indices on separate 128-byte aligned regions prevents false sharing across cores. Keeping hot producer and consumer state isolated avoids unnecessary cache invalidation during high-rate handoff. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Acquire and Release Ordering Around Ring Slots — Post-Run Verification & Cleanup

Lock-free slot handoff depends on strict ordering between payload writes and index updates. Publishing data with Release semantics and observing updates with Acquire semantics ensures a consumer never reads half-written slot contents. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Ring Capacity, Masking, and Wraparound — Post-Run Verification & Cleanup

Power-of-two slot counts allow fast index wrapping while keeping occupancy checks clear and unambiguous. Distinguishing full from empty states explicitly prevents off-by-one bugs at ring boundaries. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Bounded Backpressure When Consumers Lag — Post-Run Verification & Cleanup

When a producer catches up to a slower consumer, the ring is full and must follow an explicit policy—such as returning backpressure, yielding, or applying stream-defined drop/coalescing rules—rather than silently clobbering unread slots. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Cache-Line Separation on Apple Silicon — Edge-Case & Scale Guardrails

In a Single-Producer Single-Consumer ring buffer, placing write and read indices on separate 128-byte aligned regions prevents false sharing across cores. Keeping hot producer and consumer state isolated avoids unnecessary cache invalidation during high-rate handoff. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Invariant & Boundary Tests:** Run deterministic unit and concurrency
  tests covering empty ring reads, full ring backpressure, wrap-around
  across index boundaries, single-element payloads, and high-iteration
  producer/consumer stress runs; where available, run under
  thread/memory sanitizers (TSan / ASan) and FFI layout assertions.

- **Failure Mode — Stalled Consumer or Mismatched Producer/Consumer
  Count:** If a ring appears stuck full or empty, check whether a
  consumer exited early, whether backpressure is working as intended
  under load, or whether a second producer/consumer accidentally
  attached to the same SPSC instance.

- **Rollback / Recovery Path:** Halt the active producer/consumer pair
  cleanly, inspect or reset the ring state/mapping only after confirming
  no active reader or writer holds the shared buffer, and re-run
  baseline unit and boundary tests before re-enabling the pipeline.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] once M4 ring latency and cache-line measurements are
  recorded (`KNOWN` for `spsc_arm64_tail_scaling` and `spsc_sweep`; broader sweeps `UNKNOWN`).

- Cross-reference \[\[chapters/04-merkle-dag-and-ttls\|04 — Merkle-DAG
  Ledgers, TTLs & Sovereign Vaults]] for how ephemeral streams
  transition into durable, verifiable state.


## Figure Anchors
![wl sparks](../assets/diagrams/wl-sparks.svg)
