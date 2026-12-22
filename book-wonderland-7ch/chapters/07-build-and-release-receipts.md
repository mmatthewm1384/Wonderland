---
title: "Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses"
chapter: 9
part: "Part VI: Boundaries, Federation & Ergonomics"
status: revising
target_words: 2500
word_count: 2156
tags:
  - book/wonderland-7ch
  - book/chapter
---

# Chapter 09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses

![Chapter 09 — Terminal Ergonomics and Cleanup Harnesses: Scoped Scratch Staging and Trap-Based Teardown](../assets/diagram-09-terminal-ergonomics-cleanup-harnesses.png)


## Working Thesis

A zero-daemon architecture succeeds in daily engineering when the
terminal environment itself is fast, composable, and zero-daemon—using
Zsh workflows, targeted interactive selection, and explicit on-demand
cleanup harnesses rather than heavy terminal multiplexers, background
watchers, or ad-hoc rm commands. Clear command structure and safe
cleanup routines keep the workstation calm, inspectable, and ready to
recover.

## Current State & Constraints

- **Target Hardware & Shell Stack (KNOWN):** Apple M4 MacBook Air
  running macOS 27.0 in Zsh with iTerm2, Starship prompt, fzf, micro
  editor, Homebrew, and Rust/Python/Swift toolchains—without Neovim or
  tmux or persistent background daemons.

- **Execution & Cleanup Discipline (KNOWN):** Commands run explicitly on
  demand; cleanup/purge helpers (such as on-demand Zsh widgets/scripts
  for cycling temporary Spark/scratch environments) execute only when
  explicitly invoked, never as background daemons.

- **Boundary Conditions (KNOWN):** Interactive convenience must never
  bypass read-only inspection or explicit target boundaries—especially
  when purging temporary/scratch state or cycling micro-VM/storage
  resources.

- **Measured Shell & Cleanup Probes (`KNOWN`) vs. Widget Cycle (`UNKNOWN`):** Interactive Zsh startup (`mean 206.802 ms`, `median 202.371 ms` on `2026-12-05`) and `flow_free_purge.cpython-315.pyc --dry-run` (`0.043s` total on `2026-12-14`) are `KNOWN`; `flow_free_purge.py` / `Ctrl+X f` live widget cycle latency and unmeasured
  responsiveness, and on-demand cleanup harness execution times on macOS
  27.0 + M4 hardware remain to be measured in dedicated benchmark runs.


### Why a Lean Terminal Stack Fits Zero-Daemon Systems

When your primary interface to a system is the terminal, terminal
ergonomics shape how often you actually inspect state, verify outputs,
and tear down temporary work cleanly. Heavy terminal multiplexers or
layered background wrappers can hide process trees, complicate signal
handling, or duplicate session state you do not need on a single
workstation window/tab workflow.

A lean Zsh setup keeps control direct and transparent:

- **Native Zsh & clear prompts:** Explicit shell scripts, predictable
  exit codes (set -euo pipefail in scripts), and a clear prompt keep
  current directory, toolchain, and command status visible without
  background polling.

- **Targeted interactive filtering:** Using tools like fzf for on-demand
  selection over files, branches, or targets speeds up human navigation
  while keeping the underlying command explicit and inspectable.

- **Focused editing:** Keeping editing direct and lightweight—without
  background daemon servers running behind every buffer—matches the
  broader zero-daemon ethos.

### Composable On-Demand Commands and Widgets

To make zero-daemon workflows effortless in daily use without
introducing background services, wrap recurring steps into small,
single-purpose commands or Zsh widgets invoked only on demand:

1.  **One command, one clear responsibility:** Prefer small scripts or
    subcommands with explicit arguments over sprawling multi-purpose
    wrappers with hidden side effects.

2.  **Explicit keybindings or triggers only for on-demand actions:** A
    keybinding or shell function should trigger a concrete action right
    now (such as running a targeted purge/cycle helper for temporary
    scratch/Spark state) rather than starting a background daemon.

3.  **Echo or log what will be touched:** Make target paths, modes, and
    exit statuses clear so every interactive or scripted run leaves an
    audit trail.

### Safe Cleanup Harnesses Over Ad-Hoc Deletion

Temporary build directories, scratch disk images, TTL-bounded ephemeral
artifacts, and test outputs accumulate quickly. Left unchecked, they
clutter disks and blur what is authoritative; deleted carelessly with
broad recursive commands, they can wipe something valuable or pull down
active mounts.

A safe on-demand cleanup harness follows four rules:

- **Scope strictly to temporary/ephemeral paths:** Target explicit
  scratch, temporary, or expired ephemeral paths—never broad home or
  vault roots by accident.

- **Check for active processes or mounts first:** Inspect read-only
  whether any active process or mount is still using the target before
  removing or cycling scratch resources.

- **Prefer bounded/dry-run visibility before destructive purge:** Verify
  what matches a cleanup rule before removing files or resetting
  temporary state.

- **Confirm clean post-cleanup state:** Run a read-only check afterward
  to confirm stray temporary artifacts are gone and authoritative
  vaults/chapters remain untouched.

- **Explicit Dry-Run Gate & Active-Handle Inspection (`lsof` / Mount Checks):** Default or require a dry-run preview mode that enumerates exact candidate paths, sizes, and expiration ages without deleting anything, while running read-only open-handle and mount checks (such as `lsof +D` or mount inspection) first so any file descriptor, micro-VM process, or mounted volume holding a target aborts cleanup rather than racing active I/O.

### Keeping the Workspace Calm and Auditable

Across a multi-chapter manuscript, code crates, micro-VM images, and
external SSD vaults, small daily habits prevent entropy:

- Separate source/manuscript files, build/staging outputs, and exported
  deliverables cleanly.

- Keep scripts idempotent and re-runnable where safe so repeating a
  check or build never corrupts source inputs.

- End every session with a quick read-only sanity check so you always
  know the exact state of your machine.

## V4 Deep-Dive Expansion (09)

### On-Demand Zsh Entrypoints and Argument Discipline

A terminal-first workflow stays fast and predictable when Zsh scripts act as explicit, composable entrypoints rather than magic wrappers with hidden side effects. Every script should validate its environment and arguments upfront before touching files or launching tools.

Follow strong Zsh entrypoint discipline:

- **Strict Shell Options & Tool Checks:** Enable strict error handling (`set -euo pipefail`) and check for required tools (`pandoc`, `python3`, `shasum`, etc.) before running steps that depend on them.
- **Explicit Paths Over Implicit Assumptions:** Accept explicit directory/file arguments with sensible defaults and verify paths exist before reading or writing.
- **Predictable Exit Codes:** Return non-zero exit codes on errors and zero only when all required checks and steps succeed.

### Dry-Run Guards and Active-Handle Checks

Cleanup and teardown scripts are powerful because they remove files, stop processes, or reclaim space—which is exactly why they need safety guards before mutating anything.

Guard destructive or stateful actions first:

- **Inspect Before Mutating:** Run read-only checks (`ls`, `ps`, `lsof`, `shasum`) first to confirm exact target paths, open file descriptors, and active processes.
- **Support Dry-Run / Preview Mode:** Let cleanup or build helpers print what actions they would take without deleting files or terminating processes when previewing changes.
- **Check Active Handles & Locks:** Confirm no active process, lock file, or mounted volume depends on a target path before removing or unmounting it.

### Post-Run Verification & Stray Artifact Sweeps

A workflow is not finished when the main command returns; it is finished when you verify that the expected outputs exist, match expected checksums, and left no stray temporary files or unintended background processes behind.

Close every run with a brief verification sweep:

- **Verify Expected Outputs & Digests:** Check output file sizes, timestamps, and SHA-256 digests so you know the exact artifact produced by the run.
- **Sweep Scratch & Temporary Files:** Remove temporary staging files or test scratch directories once no longer needed, keeping source and release directories clean.
- **Confirm Zero Lingering Workers:** Check active user processes read-only so no stray child workers or background tasks remain running after the command finishes.



## Unique V4 Engineering Notes (09)

### Validating Arguments and Tools Upfront in Zsh

On-demand Zsh scripts should check required binaries, paths, and flags right at startup before making changes. Failing early with clear messages saves time and prevents half-completed runs.

### Previewing Actions and Checking Active Handles

Before cleaning files or stopping processes, inspect active handles, locks, and target paths read-only, and use dry-run previews where helpful. Checking what is in use avoids removing files or stopping processes needed by an active task.

### Sweeping Scratch Artifacts After Completion

Once a build, audit, or test finishes, verify output files and checksums and clean up temporary scratch paths. Keeping scratch directories tidy prevents stale files from being mistaken for current artifacts.

### Confirming Zero Background Workers After Exit

End on-demand workflows with a quick read-only process check to verify no stray build workers or unintended background tasks remain running. Clean exit states keep the workstation predictable for the next command.

### Validating Arguments and Tools Upfront in Zsh — Pre-Run State & Boundary Checks

On-demand Zsh scripts should check required binaries, paths, and flags right at startup before making changes. Failing early with clear messages saves time and prevents half-completed runs. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Previewing Actions and Checking Active Handles — Pre-Run State & Boundary Checks

Before cleaning files or stopping processes, inspect active handles, locks, and target paths read-only, and use dry-run previews where helpful. Checking what is in use avoids removing files or stopping processes needed by an active task. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Sweeping Scratch Artifacts After Completion — Pre-Run State & Boundary Checks

Once a build, audit, or test finishes, verify output files and checksums and clean up temporary scratch paths. Keeping scratch directories tidy prevents stale files from being mistaken for current artifacts. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Confirming Zero Background Workers After Exit — Pre-Run State & Boundary Checks

End on-demand workflows with a quick read-only process check to verify no stray build workers or unintended background tasks remain running. Clean exit states keep the workstation predictable for the next command. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Validating Arguments and Tools Upfront in Zsh — Failure & Recovery Handling

On-demand Zsh scripts should check required binaries, paths, and flags right at startup before making changes. Failing early with clear messages saves time and prevents half-completed runs. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Previewing Actions and Checking Active Handles — Failure & Recovery Handling

Before cleaning files or stopping processes, inspect active handles, locks, and target paths read-only, and use dry-run previews where helpful. Checking what is in use avoids removing files or stopping processes needed by an active task. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Sweeping Scratch Artifacts After Completion — Failure & Recovery Handling

Once a build, audit, or test finishes, verify output files and checksums and clean up temporary scratch paths. Keeping scratch directories tidy prevents stale files from being mistaken for current artifacts. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Confirming Zero Background Workers After Exit — Failure & Recovery Handling

End on-demand workflows with a quick read-only process check to verify no stray build workers or unintended background tasks remain running. Clean exit states keep the workstation predictable for the next command. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Validating Arguments and Tools Upfront in Zsh — Post-Run Verification & Cleanup

On-demand Zsh scripts should check required binaries, paths, and flags right at startup before making changes. Failing early with clear messages saves time and prevents half-completed runs. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Previewing Actions and Checking Active Handles — Post-Run Verification & Cleanup

Before cleaning files or stopping processes, inspect active handles, locks, and target paths read-only, and use dry-run previews where helpful. Checking what is in use avoids removing files or stopping processes needed by an active task. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Sweeping Scratch Artifacts After Completion — Post-Run Verification & Cleanup

Once a build, audit, or test finishes, verify output files and checksums and clean up temporary scratch paths. Keeping scratch directories tidy prevents stale files from being mistaken for current artifacts. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Confirming Zero Background Workers After Exit — Post-Run Verification & Cleanup

End on-demand workflows with a quick read-only process check to verify no stray build workers or unintended background tasks remain running. Clean exit states keep the workstation predictable for the next command. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Validating Arguments and Tools Upfront in Zsh — Edge-Case & Scale Guardrails

On-demand Zsh scripts should check required binaries, paths, and flags right at startup before making changes. Failing early with clear messages saves time and prevents half-completed runs. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Read-Only Workspace & Process Check:** Before and after running a
  Zsh workflow or cleanup harness, check directory contents and active
  processes read-only (ls, pwd, ps, pgrep) to confirm expected files
  exist and no stray background or temporary processes remain.

- **Failure Mode — Wrong Target Path, Busy Resource, or Unexpected
  Exit:** If a script or cleanup helper hits a busy resource, unexpected
  path, or non-zero exit status, stop immediately and inspect the exact
  path and active handles read-only before retrying.

- **Rollback / Recovery Path:** Do not force-delete paths with active
  handles or unverified targets; restore from version control, snapshot,
  or known-good baseline if an unintended change occurred, and re-run
  read-only verification checks.

### Beyond Solitary Sovereignty: The Shared Table

A clean terminal and a daemonless machine are not ends in themselves; they exist to clear away noise so real work—and real life—can happen in the open (`PROPOSED`). Designing systems around explicit invocation, verifiable Gems, and clean teardown means you do not spend your evenings babysitting background services or defending an isolated fortress.

At the end of the day, the measure of a zero-daemon architecture is how little of your attention it steals from the people at the table (`PROPOSED`). When every harness cleans up after itself, every Spark guest exits on slim Debian boundaries without lingering daemons, and every artifact can be verified and shared cleanly, the machine stays quiet in the corridor while you stay present at the table.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] (`KNOWN` for interactive Zsh startup and dry-run purge timing; live `Ctrl+X f` widget cycle latency `UNKNOWN`).

- Revisit \[\[00-MOC-V3\|00-MOC-V3]] to track all nine chapters

## Figure Anchors
![fig 07 forge receipt flow](../assets/diagrams/fig-07-forge-receipt-flow.svg)
