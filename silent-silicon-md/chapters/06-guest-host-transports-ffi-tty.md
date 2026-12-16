---
title: "Guest-Host Transports, FFI & Raw TTY Sessions"
chapter: 6
part: "Part VI: Boundaries, Federation & Ergonomics"
status: revising
target_words: 2500
word_count: 2264
tags:
  - book/silent-silicon
  - book/chapter
---

# Chapter 06 — Guest-Host Transports, FFI & Raw TTY Sessions

![Chapter 06 — Guest-Host Transports, FFI, and Raw TTY Sessions: Virtio Channels, Port 1024 Framing, and Termios Restore](../assets/diagram-06-guest-host-transports-ffi-tty.png)


## Working Thesis

Crossing between a macOS host and an ephemeral ARM64 guest micro-VM
stays fast, deterministic, and daemonless when transport channels
(virtio-vsock and scoped virtio-fs), foreign-function layouts (repr(C)),
and raw terminal (termios) session attachments are explicitly bounded to
the active command. Unmanaged sockets, unaligned structs, or lingering
raw-TTY states create subtle hangs and corrupted terminal
modes—requiring clear ownership, explicit timeouts, and clean
restoration on exit.

## Current State & Constraints

- **Target Hardware & OS (KNOWN):** Apple M4 MacBook Air running macOS
  27.0 with Zsh, Rust (cargo), Python, and Swift toolchains, paired with
  on-demand vfkit ARM64 micro-VMs and slim Debian guest images
  (debian:trixie-slim / debian:bookworm-slim).

- **Boundary Mechanics (KNOWN):** Crossing language or VM boundaries
  requires explicit alignment/layout rules, bounded message/transfer
  framing, and restoration of terminal (termios) state when raw mode is
  used.

- **Boundary Conditions (KNOWN):** virtio-vsock and virtio-fs work best
  when scoped to explicit tasks and closed cleanly on teardown rather
  than left open across idle periods; raw TTY mode must always restore
  saved terminal attributes (tcsetattr) even when a session aborts or
  errors.

- **Host `virtio-fs` (`KNOWN`) vs. Guest Vsock/Mount Probes (`UNKNOWN`):** Host-side `virtio_fs_host_fsync_rtt_ms` (`0.14 ms` on `20261215T212051Z`, `host_only_write_fsync_read_unlink`) and `/dev/tty` `termios` round-trip (`mean 0.0056 ms` on `2026-12-15`) are `KNOWN`; guest-side `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` remain `UNKNOWN` (`missing_sock:.../sparks/debian-trixie-core/run/vsock-agent.sock` and absent `/sbin/init` in `rootfs-trixie-arm64.raw`), along with
  raw-TTY attach/detach overhead on macOS 27.0 + M4 hardware remain to
  be measured in dedicated benchmark runs.


### Explicit Channels Over Ambient Daemons

Once a vfkit micro-VM boots a slim Debian ARM64 guest for a task, the
host still needs a way to pass instructions, exchange structured
records, share scoped files, and attach an interactive console when
required. Route those exchanges through an always-on background broker
or persistent relay daemon, and you reintroduce the exact state drift
and hidden coupling zero-daemon design avoids.

Instead, treat each host-guest channel as a scoped transport bound to
the invocation:

- **Control & structured messaging (virtio-vsock):** Provides
  socket-style host-guest communication across the VM boundary without
  depending on external network configuration or ambient TCP listeners.

- **Scoped file access (virtio-fs):** Exposes only the target paths
  needed for the current run rather than sharing broad, unmonitored host
  trees continuously.

- **Interactive console attachment:** Attaches a terminal session only
  when interactive inspection or debugging is explicitly requested,
  detaching cleanly when finished.

### Binary Framing and repr(C) FFI Discipline

When data crosses from Rust, Swift, or C into a shared buffer, a wire
stream, or an FFI boundary, implicit compiler choices around struct
padding, field alignment, endianness, or string lifetimes become silent
failure points.

To keep boundary crossings predictable:

1.  **Use explicit fixed-width types and repr(C) where crossing C/FFI:**
    Avoid relying on default Rust struct layout or inferred integer
    widths when exchanging headers or descriptors across FFI or shared
    memory.

2.  **Validate lengths and bounds before reading:** Always enforce
    maximum payload/frame lengths and check buffer bounds before
    indexing or copying bytes from an untrusted or external boundary.

3.  **Own buffer lifetimes explicitly:** Make clear which side
    allocates, populates, reads, and releases a buffer or mapping so
    pointers never outlive their backing storage.

### Raw TTY (termios) Sessions and Terminal Restoration

Interactive console attachment to a guest or remote/VM session often
switches the local terminal into **raw mode** (termios) so keystrokes,
control sequences, and window sizing pass straight through without local
line buffering or echo interference.

Raw TTY mode carries an operational hazard: if a process exits
unexpectedly, panics, or gets interrupted while the terminal is in raw
mode, the shell can be left without echo, newline translation, or
canonical line editing.

Safe raw-TTY session discipline requires three habits:

- **Snapshot termios before mutating:** Read and save the original
  terminal attributes (tcgetattr) before entering raw or cbreak mode.

- **Restore unconditionally on exit/error:** Always restore the saved
  termios configuration on normal exit, signal handling, or error
  paths—and know how to reset the terminal cleanly if a crash occurs.

- **Keep attach/detach explicit:** Attach to a session when needed,
  detach cleanly when done, and avoid leaving detached background
  console sessions holding terminal state.
- **Signal & Error Restoration (`SIGINT`, `SIGTERM`, `SIGHUP`, `SIGWINCH`, and Panic/Error Paths):** Register signal handlers and RAII/drop guards before mutating terminal flags so `SIGINT`, `SIGTERM`, `SIGHUP`, or early errors restore the saved `termios` attributes before exiting, while forwarding or handling `SIGWINCH` window-size updates cleanly without leaving raw mode active.

### Framing Wire Protocols for On-Demand Sessions

When implementing a custom binary wire protocol over a stream or
virtio-vsock connection for on-demand control or console attach:

- Include a clear message header (such as magic/version, message type,
  flags, and payload length) so frames are unambiguous.

- Handle partial reads and partial writes explicitly—stream transports
  never promise that a single read or write transfers an entire frame.

- Enforce explicit read/write deadlines or timeouts so a wedged guest or
  stalled peer cannot hang a command forever.

- **`AF_VSOCK` & `sockaddr_vm` Framing (`libc` / `nix`):** When binding or connecting over vsock using `libc` or `nix`, populate `sockaddr_vm` explicitly (`AF_VSOCK` family, reserved flags zeroed, target `svm_cid` such as host/any/guest CID, and `svm_port`) with platform-consistent struct sizes/types, then pair socket setup with length-prefixed frames and explicit `SO_RCVTIMEO` / `SO_SNDTIMEO` or poll deadlines.

## V4 Deep-Dive Expansion (06)

### Wire Framing and AF_VSOCK Session Lifecycle

Byte streams over `AF_VSOCK` (`sockaddr_vm` with guest CID and port) carry raw bytes without built-in message boundaries. A protocol running over a stream socket must frame messages explicitly—typically with a length prefix, message type/tag, and payload—so partial reads and coalesced writes never corrupt frames.

Manage session lifecycles cleanly across both ends:

- **Handle Partial Reads & Writes:** Loop reads and writes until the full frame or buffer is transferred or a concrete error/EOF occurs.
- **Explicit Session Close & Teardown:** Close sockets and release associated buffers on normal completion, peer disconnect, or protocol error so descriptors do not leak.
- **Validate Frame Lengths & Bounds:** Reject malformed or oversized length headers before allocating buffers or copying bytes.

### FFI Boundary Contracts and Ownership Rules

Crossing a Foreign Function Interface (FFI) between Rust, Python, Swift, or C removes automatic runtime safety guarantees at the boundary. Every pointer, buffer length, and error code crossing the boundary must follow a strict ownership contract.

Enforce clear FFI rules:

- **Single Clear Owner per Allocation:** Define unambiguously whether the caller or callee allocates and frees memory, and never free the same pointer twice or across incompatible allocators.
- **Explicit Bounds & Non-Null Checks:** Validate pointers and byte lengths at the boundary before slicing or copying memory.
- **Contain Errors at the Boundary:** Convert errors, status codes, or panics into explicit return codes or structured error values rather than letting unwinding cross an unsafe FFI boundary.

### Raw TTY Modes & Signal-Safe termios Restoration

Attaching an interactive terminal session to a remote or guest console requires switching the host TTY into raw mode (`termios`) so keystrokes and control sequences pass without local line buffering or echo interference. If the session exits unexpectedly without restoring `termios` flags, the user's terminal can stay stuck in raw/no-echo mode.

Protect terminal state with disciplined restoration:

- **Capture Original termios Before Mutating:** Read and save the initial terminal attributes via `tcgetattr` before applying raw mode via `tcsetattr`.
- **Restore on Every Exit Path:** Restore saved `termios` settings on normal exit, I/O errors, and signal handlers (`SIGINT`, `SIGTERM`, `SIGHUP`) so the shell prompt always returns clean.
- **Propagate Window Size & EOF Cleanly:** Handle terminal resize and clean EOF/detach sequences without leaving orphaned session state.



## Unique V4 Engineering Notes (06)

### Framing Messages Over Byte-Stream Sockets

Stream sockets such as `AF_VSOCK` deliver byte sequences without automatic message boundaries, so senders and receivers need explicit framing. Validating frame headers and handling partial reads or writes keeps protocol state synchronized.

### Ownership and Error Rules Across FFI Boundaries

Crossing language boundaries removes automatic memory-safety guarantees, making pointer lifetime and allocation ownership critical. Explicit bounds checks and status return codes prevent undefined behavior or unwound panics across foreign frames.

### Entering and Restoring Raw Terminal Modes

Interactive console sessions switch the terminal into raw mode (`termios`) so control keys pass directly to the remote or guest endpoint. Saving initial attributes beforehand and restoring them on exit, error, or signal avoids a wedged terminal.

### Handling Disconnects, EOF, and Resize Events

Clean session teardown closes socket descriptors, flushes pending state, and restores terminal attributes even when a peer disconnects abruptly. Checking window size and EOF handling keeps interactive sessions responsive and tidy.

### Framing Messages Over Byte-Stream Sockets — Pre-Run State & Boundary Checks

Stream sockets such as `AF_VSOCK` deliver byte sequences without automatic message boundaries, so senders and receivers need explicit framing. Validating frame headers and handling partial reads or writes keeps protocol state synchronized. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Ownership and Error Rules Across FFI Boundaries — Pre-Run State & Boundary Checks

Crossing language boundaries removes automatic memory-safety guarantees, making pointer lifetime and allocation ownership critical. Explicit bounds checks and status return codes prevent undefined behavior or unwound panics across foreign frames. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Entering and Restoring Raw Terminal Modes — Pre-Run State & Boundary Checks

Interactive console sessions switch the terminal into raw mode (`termios`) so control keys pass directly to the remote or guest endpoint. Saving initial attributes beforehand and restoring them on exit, error, or signal avoids a wedged terminal. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Handling Disconnects, EOF, and Resize Events — Pre-Run State & Boundary Checks

Clean session teardown closes socket descriptors, flushes pending state, and restores terminal attributes even when a peer disconnects abruptly. Checking window size and EOF handling keeps interactive sessions responsive and tidy. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Framing Messages Over Byte-Stream Sockets — Failure & Recovery Handling

Stream sockets such as `AF_VSOCK` deliver byte sequences without automatic message boundaries, so senders and receivers need explicit framing. Validating frame headers and handling partial reads or writes keeps protocol state synchronized. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Ownership and Error Rules Across FFI Boundaries — Failure & Recovery Handling

Crossing language boundaries removes automatic memory-safety guarantees, making pointer lifetime and allocation ownership critical. Explicit bounds checks and status return codes prevent undefined behavior or unwound panics across foreign frames. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Entering and Restoring Raw Terminal Modes — Failure & Recovery Handling

Interactive console sessions switch the terminal into raw mode (`termios`) so control keys pass directly to the remote or guest endpoint. Saving initial attributes beforehand and restoring them on exit, error, or signal avoids a wedged terminal. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Handling Disconnects, EOF, and Resize Events — Failure & Recovery Handling

Clean session teardown closes socket descriptors, flushes pending state, and restores terminal attributes even when a peer disconnects abruptly. Checking window size and EOF handling keeps interactive sessions responsive and tidy. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Framing Messages Over Byte-Stream Sockets — Post-Run Verification & Cleanup

Stream sockets such as `AF_VSOCK` deliver byte sequences without automatic message boundaries, so senders and receivers need explicit framing. Validating frame headers and handling partial reads or writes keeps protocol state synchronized. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Ownership and Error Rules Across FFI Boundaries — Post-Run Verification & Cleanup

Crossing language boundaries removes automatic memory-safety guarantees, making pointer lifetime and allocation ownership critical. Explicit bounds checks and status return codes prevent undefined behavior or unwound panics across foreign frames. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Entering and Restoring Raw Terminal Modes — Post-Run Verification & Cleanup

Interactive console sessions switch the terminal into raw mode (`termios`) so control keys pass directly to the remote or guest endpoint. Saving initial attributes beforehand and restoring them on exit, error, or signal avoids a wedged terminal. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Handling Disconnects, EOF, and Resize Events — Post-Run Verification & Cleanup

Clean session teardown closes socket descriptors, flushes pending state, and restores terminal attributes even when a peer disconnects abruptly. Checking window size and EOF handling keeps interactive sessions responsive and tidy. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Read-Only Socket, Mount & TTY Check:** Before and after a session,
  inspect active processes and open descriptors/mounts read-only (ps,
  pgrep, lsof, mount status) and verify normal terminal echo/line
  behavior in Zsh.

- **Failure Mode — Hung Transport, Malformed Frame, or Stuck Raw TTY:**
  If a session stalls on a socket/stream, rejects a frame, or leaves
  your Zsh terminal without echo/line discipline after an abnormal exit,
  stop further automated retries and inspect process/connection state
  read-only first.

- **Rollback / Recovery Path:** Terminate the stuck session or vfkit
  child process cleanly, close or unlink temporary local sockets/mounts
  once no active I/O holds them, run reset or restore saved termios
  state on the affected terminal, and re-run read-only diagnostics
  before starting a fresh invocation.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] (`KNOWN` for `virtio_fs_host_fsync_rtt_ms` at `0.14 ms` and `termios` at `0.0056 ms`; guest `virtio-vsock` / `virtio-fs` round-trips `UNKNOWN`).

- Cross-reference \[\[chapters/07-zero-trust-federation-sync\|07 —
  Zero-Trust Federation & Offline-First Sync Boundaries]] for
  cross-device and peer sync boundaries.
