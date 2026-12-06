---
title: "Architecture Decisions (ADRs)"
epistemic_status: KNOWN
source_type: spec
tags:
  - book/silent-silicon
  - book/research
---

# Architecture Decisions (ADRs)

## Summary

Core architectural commitments recorded for *Silent Silicon: Zero-Daemon Systems on Apple Silicon*, separating settled design choices (`KNOWN`) from open performance or scale questions (`UNKNOWN`).

## Decisions

### ADR-01: Zero-Daemon On-Demand Execution

- **Status:** KNOWN
- **Decision:** Omit persistent background daemons and idle services in favor of explicit, on-demand invocation scoped to individual tasks or sessions.
- **Rationale:** Eliminates silent state drift across sleep/wake and drive changes, reduces idle resource footprint, and keeps every state transition explicit and auditable.
- **Linked Chapters:** [[01-zero-daemon-premise|01 — The Zero-Daemon Premise]]

### ADR-02: vfkit ARM64 Micro-VMs with Slim Debian Guests

- **Status:** KNOWN
- **Decision:** Use `vfkit` on Apple Silicon with slim Debian ARM64 guest images (`debian:trixie-slim` / `debian:bookworm-slim`) rather than Ubuntu or Alpine or long-lived container daemons.
- **Rationale:** Provides isolated Linux execution on demand with predictable guest packaging and clean teardown tied to command scope.
- **Linked Chapters:** [[02-vfkit-arm64-microvms|02 — vfkit & Ephemeral ARM64 Micro-VMs]]

### ADR-03: Lock-Free SPSC Rings with ARM64 Acquire/Release Ordering

- **Status:** KNOWN
- **Decision:** Use bounded Single-Producer Single-Consumer (SPSC) shared-memory rings with explicit Acquire/Release synchronization and cache-line-separated indices for single-producer/single-consumer handoff.
- **Rationale:** Avoids background broker hops and lock contention while respecting ARM64's relaxed memory model across producer-consumer boundaries.
- **Linked Chapters:** [[03-spsc-arm64-barriers|03 — SPSC Rings & ARM64 Acquire/Release Barriers]]

### ADR-04: SHA-256 & BLAKE3 Merkle-DAG Lineage, TTL Prompts & Sovereign Storage

- **Status:** KNOWN
- **Decision:** Track durable lineage via content-addressed SHA-256 and BLAKE3 Merkle-DAG records, pair ephemeral artifacts with explicit completion prompts and a default 1440-minute TTL, and store sovereign vaults in encrypted APFS `.sparsebundle` containers, volatile scratch/RAM spaces, and partitioned 1TB external SSDs (Samsung T7 / SanDisk Extreme).
- **Rationale:** Preserves verifiable provenance and physical/cryptographic sovereignty while preventing unbounded accumulation of temporary artifacts.
- **Linked Chapters:** [[04-merkle-dag-and-ttls|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults]]

### ADR-05: Read-Only First Inspection, Epistemic Labeling & Non-Destructive Rollback

- **Status:** KNOWN
- **Decision:** Require read-only inspection prior to mutation, explicitly tag claims (`KNOWN`, `INFERRED`, `PROPOSED`, `UNKNOWN`), and define non-destructive rollback paths for stateful or runtime operations.
- **Rationale:** Prevents accidental data clobbering during fault diagnosis and keeps verification claims honest and reproducible.
- **Linked Chapters:** [[05-verification-and-recovery|05 — Reproducible Verification & Clean Rollback]]

### ADR-06: Framed Stream Transports, Explicit FFI Contracts & Raw TTY Restoration

- **Status:** KNOWN
- **Decision:** Use length-framed byte streams over `AF_VSOCK`, enforce explicit buffer ownership and status return codes across FFI boundaries, and save/restore `termios` state on exit, interrupt, or disconnect.
- **Rationale:** Prevents stream boundary ambiguity, foreign-frame panics, and wedged terminal modes during interactive or guest-host sessions.
- **Linked Chapters:** [[06-guest-host-transports-ffi-tty|06 — Guest-Host Transports, FFI & Raw TTY Sessions]]

### ADR-07: Quarantine Staging, Explicit Conflict Surfacing & Partition Recovery

- **Status:** KNOWN
- **Decision:** Stage incoming sync bundles in quarantine before promotion, surface divergent edits instead of silently overwriting local state, and verify pending state after network partitions.
- **Rationale:** Protects active working trees from unverified transfers or silent clobbering across offline/online boundaries.
- **Linked Chapters:** [[07-zero-trust-federation-sync|07 — Zero-Trust Federation & Offline-First Sync Boundaries]]

### ADR-08: Exact Keychain Identifiers, Profile Inspection & Clean Test Teardown

- **Status:** KNOWN
- **Decision:** Scope macOS Keychain lookups to exact service and account identifiers, inspect `.mobileconfig` templates before use, and remove temporary test credentials or profiles after verification.
- **Rationale:** Avoids ambient secret leakage, hardcoded credentials, and stray test state across sessions.
- **Linked Chapters:** [[08-secret-hygiene-keychain-profiles|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles]]

### ADR-09: Upfront Validation, Handle/Dry-Run Checks & Scratch Sweeps in Zsh

- **Status:** KNOWN
- **Decision:** Validate required tools, paths, and flags at script startup, inspect active handles or dry-run targets before cleanup, sweep scratch artifacts after completion, and confirm zero stray workers on exit.
- **Rationale:** Keeps on-demand Zsh workflows fast to diagnose, bounded in blast radius, and clean between runs.
- **Linked Chapters:** [[09-terminal-ergonomics-cleanup-harnesses|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses]]
