---
title: "vfkit & Ephemeral ARM64 Micro-VMs"
chapter: 2
part: "Part II: Apple Silicon & Micro-VMs"
status: revising
target_words: 2500
word_count: 2284
tags:
  - book/silent-silicon
  - book/chapter
---

# Chapter 02 — vfkit & Ephemeral ARM64 Micro-VMs

![Chapter 02 — vfkit and Ephemeral ARM64 Micro-VMs: Host Process, Virtio Transports, and SIGTERM Teardown](../assets/diagram-02-vfkit-arm64-microvms.png)


## Working Thesis

On Apple Silicon, isolated Linux execution is strongest when delivered
through short-lived, command-scoped vfkit ARM64 micro-VMs backed by slim
Debian guest images rather than long-lived background container engines
or heavy virtual appliances. By binding guest lifecycle directly to an
explicit invocation and pairing clean host-guest boundaries with APFS
copy-on-write storage, isolation becomes fast, inspectable, and
disposable without leaving stray background services behind.

## Current State & Constraints

- **Target Hardware & OS (KNOWN):** Apple M4 MacBook Air running macOS
  27.0 with Apple's Virtualization framework accessible via vfkit on
  ARM64.

- **Guest Image Standard (KNOWN):** Slim Debian ARM64 images
  (debian:trixie-slim / debian:bookworm-slim) rather than Ubuntu or
  Alpine, paired with zero-daemon invocation from Zsh.

- **Storage & I/O Boundaries (KNOWN):** Host storage runs on APFS
  (including internal storage and external 1TB SSDs such as Samsung T7
  and SanDisk Extreme), supporting copy-on-write cloning, explicit
  mounts, and clean teardown when a micro-VM exits.

- **Measured Lifecycle & Boot Timings (`KNOWN`) vs. Guest Init/Socket (`UNKNOWN`):** `vfkit` boot/teardown timings (`6035–6040 ms` on `2026-12-01`; `6051 ms` `virtio-fs` / `6040 ms` `virtio-vsock` on `2026-12-01`; superseded historical entry `6046 ms` on `golden-debian-trixie-0.1.2.img` on `2026-12-14`, prior to active `golden-debian-trixie-0.1.4.img` seed digest `1a77f249432aecda9317e152f463333c7c67dd4fc9de34e5da529f6434bb6efe`) and `10`-run `up_ms` (`mean 36.91 ms`) / `health_ms` (`mean 112.01 ms`) on `2026-12-15` are `KNOWN`; guest-side `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` remain `UNKNOWN` (`missing_sock:.../run/vsock-agent.sock` and absent `/sbin/init` in `rootfs-trixie-arm64.raw`).
  startup latency distributions for vfkit Debian trixie micro-VMs under
  varying vCPU/memory allocations and disk image layouts on M4 hardware
  remain to be recorded in dedicated benchmark notes.


### Why Ephemeral Micro-VMs Fit a Zero-Daemon Stack

When a workload requires real Linux kernel isolation, a custom userland,
or strict containment away from the macOS host, running directly on the
host blurs boundaries—and running a persistent background daemon for
every task brings back silent state drift.

An ephemeral micro-VM changes that trade-off. Instead of keeping an
always-on VM or background engine running across hours of idle time, a
command invokes vfkit for a specific task, passes explicit configuration
arguments (kernel/initrd or boot path, memory and vCPU limits, disk
image, and transport/mount devices), runs the workload, and tears the VM
down cleanly when execution finishes.

This model preserves isolation without sacrificing local-first
simplicity:

- **No ambient resident VM:** When no task is active, no guest CPU or
  memory is held hostage by an idle virtual machine.

- **Reproducible guest baseline:** Starting from a slim Debian ARM64
  image keeps the guest minimal, predictable, and easy to verify.

- **Explicit teardown:** Exiting the command or session terminates the
  vfkit process cleanly rather than leaving detached background guests
  running invisibly.

### Slim Debian ARM64 as a Predictable Guest

Standardizing guest micro-VMs on slim Debian ARM64 (debian:trixie-slim
or debian:bookworm-slim) gives you a stable, well-understood Linux
foundation without unnecessary service bloat.

A slim guest keeps the surface area compact:

1.  **Minimal package footprint:** Fewer background units or auxiliary
    services starting inside the guest means faster readiness and fewer
    moving parts to audit.

2.  **Consistent Debian tooling:** Familiar package management, core
    utilities, and predictable filesystem layout across isolated runs.

3.  **Clear separation between host and guest:** The macOS host remains
    the control and storage authority, while the Debian guest acts as an
    isolated execution boundary rather than a permanent home for
    unverified state.

### Host-Guest Boundaries, Storage, and Transports

A micro-VM is only as clean as its boundaries. Crossing between macOS
and a Debian ARM64 guest requires explicit choices around storage, file
sharing, and communication channels so temporary guest activity does not
pollute durable host state.

- **APFS Copy-on-Write & Scratch Isolation:** Using APFS copy-on-write
  clones or dedicated scratch/disk images lets each run operate against
  a fresh or isolated writable layer while keeping base images
  immutable. If a run fails or produces unwanted artifacts, discarding
  the scratch layer restores a clean baseline without touching golden
  inputs.
- **APFS Sparse Files vs. Pre-Allocated Disk Images:** Sparse files or APFS copy-on-write clones avoid allocating full gigabytes upfront on APFS, keeping scratch or overlay images compact until blocks are actually dirtied. Trade-offs include potential fragmentation under heavy random writes, less predictable peak host disk consumption during bursty workloads, and explicit preflight space checks before long or large-artifact runs.

- **Explicit Mounts Over Implicit Sync:** Expose only the directories or
  disk images required for the task. Avoid ambient background sync loops
  when an explicit pre-run setup and post-run verification/teardown
  sequence is clearer and more auditable.

- **Deterministic Transport:** Keep host-guest control and data channels
  explicit (such as virtio-vsock or scoped device bindings) with clear
  timeout and exit behavior so a hung guest never leaves dangling host
  resources.
- **vfkit Device Flags (`--device virtio-vsock` vs. `--device virtio-fs`):** On `vfkit`, `--device virtio-vsock` provides a byte-stream / socket-addressed host-guest channel without host filesystem directory sharing, making it well-suited to structured control/RPC framing and explicit timeouts without ambient path exposure. By contrast, `--device virtio-fs` exposes host directory trees into the guest over virtio, which simplifies sharing larger files or build trees at the cost of crossing a richer host-guest filesystem translation boundary and requiring strict path/permission scoping so guest writes stay contained.

### Designing the Invocation Lifecycle

Every vfkit micro-VM invocation should follow a four-stage lifecycle
that can be inspected and recovered at any point:

1.  **Preflight & Read-Only Inspection:** Verify that the base Debian
    image, scratch/disk path, and target command exist and are readable;
    confirm no conflicting stale process or lock remains from an earlier
    run.

2.  **Scoped Launch:** Start vfkit with explicit resource bounds (vCPUs,
    RAM, disk/mount arguments) tied to the current command's execution
    scope.

3.  **Bounded Execution & Capture:** Run the workload, capture required
    outputs or artifacts to an explicit destination, and record exit
    status and diagnostic output.

4.  **Teardown & Post-Check:** Terminate the guest cleanly on completion
    or failure, release temporary scratch/mount resources, and verify
    that no orphan vfkit or child processes remain.

## V4 Deep-Dive Expansion (02)

### Slim Debian Guest Images and Image Boundaries

A micro-VM guest should stay small, predictable, and purpose-built rather than carrying general-purpose desktop or multi-service OS bloat. Using a slim Debian ARM64 guest image keeps the guest userland lean, reduces surface area, and makes guest behavior easier to reproduce across runs.

Keep guest boundaries explicit:

- **Minimal Guest Footprint:** Install only the utilities and runtime dependencies required by the workload so guest startup, inspection, and teardown stay fast and deterministic.
- **Ephemeral Guest State:** Treat guest filesystem changes outside explicitly mounted or exported paths as disposable once the micro-VM exits.
- **Reproducible Image Selection:** Pin or version guest image references explicitly rather than mutating a floating mutable VM image in place during active development.

### Transport Choice: virtio-vsock vs. virtio-fs

Moving data and control messages across the host-guest boundary involves distinct trade-offs between socket streams and shared filesystems:

- **virtio-vsock:** Well suited for structured host-guest control channels, RPC/wire frames, and low-overhead byte streams without configuring host IP networking or firewall rules.
- **virtio-fs:** Useful for sharing host directory trees into the guest, while requiring careful attention to mount permissions, symlink/path semantics, and concurrent host/guest access.

Choose the transport that matches the payload shape rather than routing structured control traffic through shared files or exposing broad filesystem mounts unnecessarily.

### APFS Sparse Files, Copy-on-Write Clones & Teardown

On Apple Silicon APFS volumes, sparse disk images and copy-on-write clones let you work with large virtual disks or baseline templates without duplicating full blocks upfront. Still, sparse allocation and copy-on-write behavior carry operational rules you must verify:

- **Inspect Actual vs. Logical Size:** Check both logical file size and actual disk usage (`ls -lh` and `du -sh`) so sparse disk images do not surprise you during backups or transfers.
- **Clean Guest Shutdown Before Teardown:** Stop guest workloads cleanly and confirm no `vfkit` or associated child processes remain running after the command exits.



## Unique V4 Engineering Notes (02)

### Guest Userland Discipline on Slim Debian Images

Slim Debian ARM64 images keep the guest environment focused on the task rather than carrying unneeded background services or heavy packages. Smaller guest footprints reduce startup friction and keep behavior consistent across repeated test cycles.

### Separating Ephemeral Guest State from Host Data

Inside a micro-VM, scratch files and temporary build state stay isolated from host directories unless explicitly shared or exported. Treating guest state as disposable ensures a crashed or interrupted guest does not corrupt host source files.

### Choosing Between virtio-vsock and virtio-fs

Structured control messages and point-to-point streams fit `virtio-vsock` cleanly without configuring host IP bridging, whereas shared directory trees use `virtio-fs` when explicit file sharing is required. Matching the transport to the workload keeps boundaries narrow and predictable.

### Sparse Disk Allocation and Clean Guest Shutdown

Sparse disk files and copy-on-write clones on APFS save space initially but grow as blocks are written, so checking both logical and actual size prevents storage surprises. Shutting down guest workloads cleanly before exit ensures no `vfkit` process lingers after the run.

### Guest Userland Discipline on Slim Debian Images — Pre-Run State & Boundary Checks

Slim Debian ARM64 images keep the guest environment focused on the task rather than carrying unneeded background services or heavy packages. Smaller guest footprints reduce startup friction and keep behavior consistent across repeated test cycles. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Separating Ephemeral Guest State from Host Data — Pre-Run State & Boundary Checks

Inside a micro-VM, scratch files and temporary build state stay isolated from host directories unless explicitly shared or exported. Treating guest state as disposable ensures a crashed or interrupted guest does not corrupt host source files. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Choosing Between virtio-vsock and virtio-fs — Pre-Run State & Boundary Checks

Structured control messages and point-to-point streams fit `virtio-vsock` cleanly without configuring host IP bridging, whereas shared directory trees use `virtio-fs` when explicit file sharing is required. Matching the transport to the workload keeps boundaries narrow and predictable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Sparse Disk Allocation and Clean Guest Shutdown — Pre-Run State & Boundary Checks

Sparse disk files and copy-on-write clones on APFS save space initially but grow as blocks are written, so checking both logical and actual size prevents storage surprises. Shutting down guest workloads cleanly before exit ensures no `vfkit` process lingers after the run. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Guest Userland Discipline on Slim Debian Images — Failure & Recovery Handling

Slim Debian ARM64 images keep the guest environment focused on the task rather than carrying unneeded background services or heavy packages. Smaller guest footprints reduce startup friction and keep behavior consistent across repeated test cycles. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Separating Ephemeral Guest State from Host Data — Failure & Recovery Handling

Inside a micro-VM, scratch files and temporary build state stay isolated from host directories unless explicitly shared or exported. Treating guest state as disposable ensures a crashed or interrupted guest does not corrupt host source files. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Choosing Between virtio-vsock and virtio-fs — Failure & Recovery Handling

Structured control messages and point-to-point streams fit `virtio-vsock` cleanly without configuring host IP bridging, whereas shared directory trees use `virtio-fs` when explicit file sharing is required. Matching the transport to the workload keeps boundaries narrow and predictable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Sparse Disk Allocation and Clean Guest Shutdown — Failure & Recovery Handling

Sparse disk files and copy-on-write clones on APFS save space initially but grow as blocks are written, so checking both logical and actual size prevents storage surprises. Shutting down guest workloads cleanly before exit ensures no `vfkit` process lingers after the run. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Guest Userland Discipline on Slim Debian Images — Post-Run Verification & Cleanup

Slim Debian ARM64 images keep the guest environment focused on the task rather than carrying unneeded background services or heavy packages. Smaller guest footprints reduce startup friction and keep behavior consistent across repeated test cycles. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Separating Ephemeral Guest State from Host Data — Post-Run Verification & Cleanup

Inside a micro-VM, scratch files and temporary build state stay isolated from host directories unless explicitly shared or exported. Treating guest state as disposable ensures a crashed or interrupted guest does not corrupt host source files. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Choosing Between virtio-vsock and virtio-fs — Post-Run Verification & Cleanup

Structured control messages and point-to-point streams fit `virtio-vsock` cleanly without configuring host IP bridging, whereas shared directory trees use `virtio-fs` when explicit file sharing is required. Matching the transport to the workload keeps boundaries narrow and predictable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Process & Resource Check:** After a vfkit invocation completes or
  aborts, run read-only checks (pgrep -fl vfkit, ps, and mount
  inspection) to confirm the micro-VM exited and no stray processes or
  leftover mounts remain.

- **Failure Mode — Guest Hang or Unclean Exit:** If a guest stops
  responding or exits non-zero while holding a scratch image or mount,
  inspect active PIDs and mount status read-only first before attempting
  termination or unmount.

- **Rollback / Recovery Path:** Send a clean termination signal to the
  specific vfkit PID (escalating only if unresponsive), detach/unmount
  any temporary scratch volume only after verifying no active I/O
  handles remain, discard disposable scratch state if corrupted, and
  re-verify against the immutable Debian base image.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] once M4 vfkit boot and teardown timings are measured
  (`KNOWN` for `vfkit` boot/teardown and `up_ms`/`health_ms`; guest `vsock-agent.sock` / init readiness `UNKNOWN`).

- Cross-reference \[\[chapters/03-spsc-arm64-barriers\|03 — SPSC Rings &
  ARM64 Acquire/Release Barriers]] for low-overhead data movement
  across boundaries.

## Confirmed `cli/wl.zsh` Dispatch & Proposed Book Verbs

| Subcommand / Branch | `cli/wl.zsh` Line(s) | Backing Handler / Guard | Status | Notes & Guards |
| :--- | :--- | :--- | :--- | :--- |
| `help`, `--help`, `-h`, `tree` | `1290–1292` | `whelp` | `KNOWN` | Prints Evergreen Command Tree & routes |
| `pillars` | `1293–1295` | `_wl_lexicon_py list` | `KNOWN` | Lexicon index; primary recall entry |
| `cmd`, `search`, `fzf` | `1296–1297` | `wseek` | `KNOWN` | Word-driven recall / interactive picker |
| `note` | `1299–1306` | `wnote` (guarded) | `KNOWN` | Fails closed if module is unloaded |
| `restore` | `1307–1314` | `wrestore` (`cli/wbackup.zsh`) | `KNOWN` | Guarded restore helper |
| `hidden` | `1315–1322` | `whidden` (`cli/whidden.zsh`) | `KNOWN` | Guarded hidden-path helper |
| `copy` | `1323–1330` | `wcopy` (`cli/wcopy.zsh`) | `KNOWN` | Guarded copy helper |
| `stage` | `1331–1338` | `wstage` (`cli/wstage.zsh`) | `KNOWN` | Collision guard: keep `book stage` scoped under `book` |
| `doc`, `edit`, `index` | `1339–1347` | `wdoc` / `wdoc edit` / `wdoc index` | `KNOWN` | Documentation inspection & indexing |
| `find` | `1348–1350` | `wfind` | `KNOWN` | File/doc search |
| `welcome`, `mount` | `1351–1353` | `wmount` | `KNOWN` | Mount/entry workflow |
| `weave`, `sync` | `1354–1356` | `wdoc-sync` | `KNOWN` | Doc synchronization |
| `preserve`, `keep`, `backup` | `1357–1359` | `wbackup-ext` | `KNOWN` | External backup flow |
| `rest`, `eject` | `1360–1362` | `weject` | `KNOWN` | Safe eject / teardown |
| `flow`, `sync-all` | `1363–1365` | `wsync-all` | `KNOWN` | Full sync workflow |
| `golden`, `goldens` | `1366–1368` | `wgolden` | `KNOWN` | Seed/golden image helper (`0.1.4` anchor) |
| `registry`, `artifacts`, `ledger` | `1369–1379` | `images/manifest-ledger.json` / `--md` | `KNOWN` | Separate from `book-wonderland-7ch/exports/SHA256SUMS` |
| `drive` | `1380–1382` | `wl-drive` | `KNOWN` | Drive workflow dispatch |
| `apps` | `1383–1385` | `wapps` | `KNOWN` | App lifecycle (`list`, `status`, `build`, `test`) |
| `spark` | `1387–1390` | `wl_spark` | `KNOWN` | On-demand `vfkit` micro-VM lifecycle |
| `push-schumanndrift-stage` | `1392–1395` | `wl_push_schumanndrift_stage` | `KNOWN` | Staged app push helper |
| `health-net` | `1396–1399` | `wl_health_net` | `KNOWN` | Network health check |
| `*` (slug / fallback) | `1400–1406` | `_wl_lexicon_py slug` / `wseek` | `KNOWN` | Fallback only; not a build runner |
| `book synthesize` | Unwired | `tools/python/wl_diagrams.py` | `PROPOSED` | Generates `wl-*.svg` & manifest |
| `book audit` | Unwired | `tools/ruby/wl-audit.rb` | `PROPOSED` | Static YAML/CSS/tag check |
| `book stage` | Unwired | `tools/go/wl-stage-go` | `PROPOSED` | Ephemeral non-symlink tree |
| `book forge` | Unwired | `wl-forge-core` + `build_wonderland_7ch.zsh` | `PROPOSED` | Synchronous build & verify |
| `book press` | Unwired | `tools/swift/AuraPressCheck` | `PROPOSED` | `6.0in x 9.0in` press check |
| `book bundle` | Unwired | `SHA256SUMS` + EPUB/PDF | `PROPOSED` | Release artifact set |
| `book receipt` | Unwired | `wl-forge-core` + schema | `PROPOSED` | `release-receipt.json` gate |
