---
title: "Reproducible Verification & Clean Rollback"
chapter: 5
part: "Part V: Verification & Rollback"
status: revising
target_words: 2500
word_count: 2239
tags:
  - book/wonderland-7ch
  - book/chapter
---

# Chapter 05 — Reproducible Verification & Clean Rollback

![Chapter 05 — Reproducible Verification and Clean Rollback: Staged Builds, SHA-256 Gates, Snapshots, and Recovery](../assets/diagram-05-verification-and-recovery.png)


## Working Thesis

A zero-daemon system earns its reliability through reproducible
verification and non-destructive rollback—never through optimism or
silent state repair. By separating read-only inspection from mutation,
grounding every claim in observed evidence, and providing deterministic
rollback paths when an invocation or migration fails, systems on Apple
Silicon remain recoverable even under unexpected faults.

## Current State & Constraints

- **Target Environment & Toolchain (KNOWN):** Apple M4 MacBook Air
  running macOS 27.0 with Zsh, Rust (cargo), Python, and Swift
  toolchains, paired with on-demand vfkit ARM64 micro-VMs, slim Debian
  guest images, SPSC shared-memory rings, and SHA-256 / BLAKE3
  Merkle-DAG ledgers.

- **Operational Standards (KNOWN):** Read-only inspection precedes
  mutation; claims distinguish between KNOWN, INFERRED, PROPOSED, and
  UNKNOWN; recovery and auditability take precedence over ad-hoc speed
  or clever shortcuts.

- **Boundary Conditions (KNOWN):** Verification harnesses and rollback
  steps only confirm what actually ran; an untested path or unmeasured
  metric remains UNKNOWN until executed and recorded. Rollback must
  avoid clobbering diagnostic evidence before inspecting failure state.

- **Measured Verification & Recovery Timings (`KNOWN`) vs. Full Suite (`UNKNOWN`):** `cargo test --workspace` (`1926.632 ms` in `20261214T160511Z`; `7/7` unit tests in `1.175s` on `2026-12-14`), `SHA256SUMS` checks (`37.427–68.464 ms`), `64 MiB` corrupt-artifact detect/rollback (`351 ms` on `2026-12-01`), and `run_manifest_sha256` (`1.500 ms` on `2026-12-14`) are `KNOWN`; full end-to-end multi-component suite runtime remains `UNKNOWN`.
  test-harness isolation overhead, and rollback recovery times across
  full micro-VM, SPSC ring, and Merkle-DAG scenarios on M4 hardware
  remain to be measured in dedicated benchmark runs.


### Evidence Over Assumption in Verification

Writing code or designing an architecture is only half the work; proving
how it behaves under real conditions is where zero-daemon engineering
proves its discipline. Without repeatable verification, assumptions
quietly harden into lore—a test assumed to pass, a cleanup step assumed
to run on exit, or a recovery path assumed to work without ever being
exercised.

A disciplined verification practice enforces three rules:

1.  **Never treat unexecuted checks as passed:** A planned check, a
    compiled binary, or a clean diff is not proof of runtime behavior
    until the corresponding verification command runs and its outcome is
    observed.

2.  **Label epistemic status clearly:** Separate what is KNOWN (directly
    observed in a run, log, or test), INFERRED (logically derived from
    known facts), PROPOSED (a design or step not yet executed), and
    UNKNOWN (not yet measured or verified).

3.  **Keep runs reproducible:** Pin inputs, manifests, and environment
    assumptions where possible so another run—or a later check on the
    same machine—produces comparable, auditable results.

### Read-Only Inspection Before Mutation

When investigating a system state, diagnosing a fault, or preparing a
change, jumping straight into destructive or mutating commands increases
the risk of obscuring root causes or damaging good data.

Starting with **read-only inspection** gives you a clear baseline before
anything changes:

- **Inspect process and resource state first:** Check active processes,
  open handles, mount status, and workspace layout without altering
  them.

- **Verify preconditions and blast radius:** Confirm which paths,
  volumes, micro-VM images, or ledger entries are in scope—and which are
  strictly off-limits—before applying changes.

- **Capture diagnostic context while intact:** When a failure occurs,
  inspect error output, lock state, and lineage/digest status before
  running cleanup or reset routines so you know what failed and why.

### Designing Non-Destructive Rollback Paths

Every stateful, storage, or runtime operation should pair its forward
path with an explicit **rollback path**. When something goes wrong
mid-flight—an interrupted build, a hung micro-VM, a failed state
transition, or a mismatched digest—recovery should be deliberate and
reversible rather than improvised.

Effective rollback designs share four traits:

- **Explicit stop conditions:** Define clear triggers for halting
  execution immediately rather than continuing blindly after an error or
  invariant violation.

- **Preservation of known-good baselines:** Keep immutable base images,
  verified snapshots, or prior valid states untouched so rollback
  restores a known-good point rather than guessing.

- **Ordered teardown:** Stop active consumers/producers or micro-VM
  processes before detaching mounts or discarding scratch layers,
  reducing the chance of torn files or wedged handles.

- **Post-rollback verification:** After rolling back, run read-only
  checks and targeted tests to confirm the system returned to a clean,
  consistent state before resuming normal work.
- **APFS `.sparsebundle` & Copy-on-Write Snapshot/Rollback Boundaries:** Pair container detachment with explicit snapshot/rollback boundaries. A copy-on-write clone or snapshot captures point-in-time blocks cheaply without duplicating untouched data, whereas an APFS `.sparsebundle` wraps a virtual volume inside band files that must be cleanly unmounted/detached before rolling back or reclaiming space. Rolling back a mounted bundle or active CoW working tree without halting writers or detaching handles risks torn bands, stale file descriptors, or divergence between ledger metadata and underlying blocks.

### Building a Layered Verification Harness

Because a zero-daemon stack spans multiple layers—CLI invocation,
micro-VM lifecycles, lock-free data paths, and content-addressed
storage—verification works best when structured in layers rather than
relying on a single monolithic check:

- **Unit & Invariant Layer:** Fast, isolated tests validating core
  logic—such as SPSC ring empty/full/wrap-around behavior, TTL
  expiration boundaries, and Merkle-DAG digest/lineage checks.

- **Integration & Boundary Layer:** Checks across component
  boundaries—verifying FFI layout/alignment contracts, micro-VM launch
  and teardown behavior, and vault mount/unmount hygiene.

- **End-to-End & Fault-Recovery Layer:** Scenarios that exercise full
  workflows and intentional interruption or failure paths, confirming
  clean cleanup and accurate reporting when errors occur.

**Deterministic Verification vs. Unverified Assumptions:** Treat repeated identical runs yielding matching digests, exit codes, and invariant checks as *deterministic evidence*—not proof of unrelated liveness, long-horizon stability, or unexercised failure modes. Label unmeasured timings, untested OS/kernel combinations, and external side effects explicitly as *unverified assumptions* or *unknowns* until observed under concrete test conditions.

## V4 Deep-Dive Expansion (05)

### Read-Only Pre-Flight & Digest Verification

Every verification or recovery pass should start with read-only inspection before mutating files, removing artifacts, or touching storage volumes. Reading first establishes what actually exists on disk rather than relying on memory or assumptions.

Standard read-only pre-flight checks include:

- **Presence, Size & Timestamp Checks:** Inspect target files and directories (`ls -lh`) to verify expected paths, non-empty sizes, and recent build timestamps.
- **Checksum Verification:** Compute and compare SHA-256 digests (`shasum -a 256`) on compiled outputs and critical manifests to detect silent changes or incomplete writes.
- **Process & Mount Checks:** Inspect active processes and mount state read-only before running builds, cleanups, or vault operations.

### Fault Modes, Partial Writes & Blast-Radius Limits

Real workflows fail in specific ways: an interrupted `pandoc` or Python run can leave a partial or stale output, a bad input can cause a script error, or a wrong path argument can threaten unrelated files.

Contain blast radius with three habits:

- **Fail Fast on Missing Inputs or Tools:** Check required binaries and source files before writing outputs so missing prerequisites abort cleanly.
- **Stage Before Finalizing:** Write intermediate compiled artifacts to a build staging directory first and verify outputs before treating release artifacts as ready.
- **Scope Paths Explicitly:** Pass explicit source and build paths rather than relying on implicit working directories or broad wildcard deletions.

### Deterministic Rollback & Clean Re-Run Sequence

When verification fails or an edit introduces formatting or structural issues, rollback should be fast, reversible, and leave zero stray files behind:

1. **Halt on Verification Failure:** Stop immediately if word-count audits, compiled Markdown checks, or output checksums fail.
2. **Preserve Source Chapters:** Keep source Markdown files intact or restore from a known clean backup/snapshot if a mutation went wrong.
3. **Clean Stale Build Outputs & Re-Run:** Remove broken export/build artifacts if needed, run the build script on demand, and re-verify SHA-256 checksums and file listings.



## Unique V4 Engineering Notes (05)

### Inspecting State Read-Only Before Any Change

Every verification or recovery pass starts with read-only checks (`ls`, `shasum`, process and mount inspection) before modifying files or deleting artifacts. Confirming actual disk state first prevents blind edits or accidental removals.

### Handling Interrupted Builds and Partial Outputs

A build or export interrupted by an error or signal can leave incomplete or outdated output files. Checking file timestamps, sizes, and SHA-256 digests catches half-written artifacts before they are treated as final.

### Isolating Faults Within Explicit Paths

Passing explicit source, build, and export paths keeps operations scoped to the intended directory tree. Clear path boundaries limit the blast radius if a script encounters bad input or a missing dependency.

### Stepwise Rollback Without Leaving Scratch Residue

When a change or build fails verification, stop immediately, keep source files safe or restore from backup, remove any broken build outputs, and re-run the on-demand build cleanly. Finish by re-checking digests and confirming no stray files remain.

### Inspecting State Read-Only Before Any Change — Pre-Run State & Boundary Checks

Every verification or recovery pass starts with read-only checks (`ls`, `shasum`, process and mount inspection) before modifying files or deleting artifacts. Confirming actual disk state first prevents blind edits or accidental removals. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Handling Interrupted Builds and Partial Outputs — Pre-Run State & Boundary Checks

A build or export interrupted by an error or signal can leave incomplete or outdated output files. Checking file timestamps, sizes, and SHA-256 digests catches half-written artifacts before they are treated as final. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Isolating Faults Within Explicit Paths — Pre-Run State & Boundary Checks

Passing explicit source, build, and export paths keeps operations scoped to the intended directory tree. Clear path boundaries limit the blast radius if a script encounters bad input or a missing dependency. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Stepwise Rollback Without Leaving Scratch Residue — Pre-Run State & Boundary Checks

When a change or build fails verification, stop immediately, keep source files safe or restore from backup, remove any broken build outputs, and re-run the on-demand build cleanly. Finish by re-checking digests and confirming no stray files remain. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Inspecting State Read-Only Before Any Change — Failure & Recovery Handling

Every verification or recovery pass starts with read-only checks (`ls`, `shasum`, process and mount inspection) before modifying files or deleting artifacts. Confirming actual disk state first prevents blind edits or accidental removals. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Handling Interrupted Builds and Partial Outputs — Failure & Recovery Handling

A build or export interrupted by an error or signal can leave incomplete or outdated output files. Checking file timestamps, sizes, and SHA-256 digests catches half-written artifacts before they are treated as final. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Isolating Faults Within Explicit Paths — Failure & Recovery Handling

Passing explicit source, build, and export paths keeps operations scoped to the intended directory tree. Clear path boundaries limit the blast radius if a script encounters bad input or a missing dependency. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Stepwise Rollback Without Leaving Scratch Residue — Failure & Recovery Handling

When a change or build fails verification, stop immediately, keep source files safe or restore from backup, remove any broken build outputs, and re-run the on-demand build cleanly. Finish by re-checking digests and confirming no stray files remain. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Inspecting State Read-Only Before Any Change — Post-Run Verification & Cleanup

Every verification or recovery pass starts with read-only checks (`ls`, `shasum`, process and mount inspection) before modifying files or deleting artifacts. Confirming actual disk state first prevents blind edits or accidental removals. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Handling Interrupted Builds and Partial Outputs — Post-Run Verification & Cleanup

A build or export interrupted by an error or signal can leave incomplete or outdated output files. Checking file timestamps, sizes, and SHA-256 digests catches half-written artifacts before they are treated as final. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Isolating Faults Within Explicit Paths — Post-Run Verification & Cleanup

Passing explicit source, build, and export paths keeps operations scoped to the intended directory tree. Clear path boundaries limit the blast radius if a script encounters bad input or a missing dependency. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Stepwise Rollback Without Leaving Scratch Residue — Post-Run Verification & Cleanup

When a change or build fails verification, stop immediately, keep source files safe or restore from backup, remove any broken build outputs, and re-run the on-demand build cleanly. Finish by re-checking digests and confirming no stray files remain. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Harness & Baseline Check:** Run targeted unit, integration, and
  verification checks across affected components and inspect resulting
  status, logs, and workspace state read-only to confirm no stray
  artifacts or lingering processes remain.

- **Failure Mode — Verification Failure or Partial Rollback:** If a
  verification check fails or a rollback step encounters a busy handle,
  stale lock, or unexpected state, stop further automated mutations and
  record the exact failing command, exit status, and inspected state.

- **Rollback / Recovery Path:** Restore from the last verified baseline,
  snapshot, or known-good configuration, clear temporary scratch/lock
  state only after confirming no active processes hold it, and re-run
  read-only diagnostics plus targeted verification checks before
  declaring recovery complete.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] once verification suite and rollback timings are measured
  (`KNOWN` for workspace tests, checksum/rollback/manifest timings; full end-to-end suite runtime `UNKNOWN`).

- Revisit \[\[00-MOC\|00-MOC]] to update chapter statuses from planned

## Figure Anchors
![wl veil](../assets/diagrams/wl-veil.svg)
![fig 05 veil containment](../assets/diagrams/fig-05-veil-containment.svg)
![fig 05 secret hygiene](../assets/diagrams/fig-05-secret-hygiene.svg)
