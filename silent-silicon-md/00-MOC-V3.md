---
title: "Silent Silicon: Zero-Daemon Systems on Apple Silicon"
author: "Matthew Ross Mahaney"
status: v3-compiled
tags:
  - book/silent-silicon
  - book/moc
---

# Silent Silicon: Zero-Daemon Systems on Apple Silicon — Map of Content (V3)

## Book Thesis & Scope

Systems on Apple Silicon operate with higher determinism, lower idle overhead, and clearer auditability when built around explicit, on-demand invocation rather than persistent background daemons. This manuscript covers zero-daemon architecture, `vfkit` ARM64 micro-VMs with slim Debian guest images, lock-free Single-Producer Single-Consumer (SPSC) shared memory rings with ARM64 Acquire/Release barriers, content-addressed SHA-256 and BLAKE3 Merkle-DAG ledgers, bounded TTL lifecycles, verifiable rollback paths, guest-host transports/FFI/raw-TTY sessions, zero-trust federation and offline-first sync boundaries, Keychain secret hygiene and configuration profiles, and Zsh terminal ergonomics with safe cleanup harnesses.

## Manuscript Sequence

### Part I: The Zero-Daemon Premise

- [[01-zero-daemon-premise|01 — The Zero-Daemon Premise]] (status: v3-compiled, word_count: 2115)

### Part II: Apple Silicon & Micro-VMs

- [[02-vfkit-arm64-microvms|02 — vfkit & Ephemeral ARM64 Micro-VMs]] (status: v3-compiled, word_count: 2282)

### Part III: Lock-Free Data Paths

- [[03-spsc-arm64-barriers|03 — SPSC Rings & ARM64 Acquire/Release Barriers]] (status: v3-compiled, word_count: 2552)

### Part IV: Storage, TTLs & Lineage

- [[04-merkle-dag-and-ttls|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults]] (status: v3-compiled, word_count: 2350)

### Part V: Verification & Rollback

- [[05-verification-and-recovery|05 — Reproducible Verification & Clean Rollback]] (status: v3-compiled, word_count: 2237)

### Part VI: Boundaries, Federation & Ergonomics

- [[06-guest-host-transports-ffi-tty|06 — Guest-Host Transports, FFI & Raw TTY Sessions]] (status: v3-compiled, word_count: 2262)
- [[07-zero-trust-federation-sync|07 — Zero-Trust Federation & Offline-First Sync Boundaries]] (status: v3-compiled, word_count: 2117)
- [[08-secret-hygiene-keychain-profiles|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles]] (status: v3-compiled, word_count: 2070)
- [[09-terminal-ergonomics-cleanup-harnesses|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses]] (status: v3-compiled, word_count: 2154)

## Supporting Notes & Research

- [[architecture-decisions|Architecture Decisions (ADRs)]]
- [[benchmarks-and-traces|Benchmarks, Traces & Hardware Notes]]
- [[claims-and-evidence|Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)]]
- [[01-09-link-wordcount-benchmark-audit|Link, Word-Count & Benchmark Staging Audit (01–09)]]

## Templates & Exports

- Chapter template: [[Chapter-Template|Chapter Template]]
- Research note template: [[Research-Note-Template|Research Note Template]]
- Compiled outputs target: `exports/` (assemble in numeric chapter order before exporting via Pandoc; strip Obsidian callouts and resolve wikilinks prior to external publication).
- Current raw word total across Chapters 01–09 in `silent-silicon-md`: `21,490` words (`22,262` including `00-MOC-V3.md` and `01-09-link-wordcount-benchmark-audit.md`).

## V3 Build & Word-Count Ledger

- **Chapters 01–09 Normalized Body Words:** `20139` words across 9 chapters
  - `01-zero-daemon-premise`: `2115` words
  - `02-vfkit-arm64-microvms`: `2282` words
  - `03-spsc-arm64-barriers`: `2552` words
  - `04-merkle-dag-and-ttls`: `2350` words
  - `05-verification-and-recovery`: `2237` words
  - `06-guest-host-transports-ffi-tty`: `2262` words
  - `07-zero-trust-federation-sync`: `2117` words
  - `08-secret-hygiene-keychain-profiles`: `2070` words
  - `09-terminal-ergonomics-cleanup-harnesses`: `2154` words
- **V3 EPUB Export:** `exports/silent-silicon-zero-daemon.epub` (`59659` bytes, `sha256: 07bfee532eb146fa99d15d35d5167afbe7fbdd6c0cff831e003a21959176433b`)
- **V3 PDF Export:** `exports/silent-silicon-zero-daemon.pdf` (`236908` bytes, `sha256: ce393621292619ab8fea2d261810442e0cd649be41eabe83e92f4e323c6e21ff`)
