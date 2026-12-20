---
title: "Silent Silicon — V3 Master Map of Content"
status: v3-compiled
benchmark_sync: V12+20261214T222722Z
---

# 00 — Master Map of Content (V3)

## Chapters (01–10)

- [[01-zero-daemon-premise|01 — The Zero-Daemon Premise]]
- [[02-vfkit-arm64-microvms|02 — vfkit & Ephemeral ARM64 Micro-VMs]]
- [[03-spsc-arm64-barriers|03 — SPSC Rings & ARM64 Acquire/Release Barriers]]
- [[04-merkle-dag-and-ttls|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults]]
- [[05-verification-and-recovery|05 — Reproducible Verification & Clean Rollback]]
- [[06-guest-host-transports-ffi-tty|06 — Guest-Host Transports, FFI & Raw TTY Sessions]]
- [[07-zero-trust-federation-sync|07 — Zero-Trust Federation & Offline-First Sync Boundaries]]
- [[08-secret-hygiene-keychain-profiles|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles]]
- [[09-terminal-ergonomics-cleanup-harnesses|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses]]
- [[10-shared-table-zero-daemon-restraint|10 — The Shared Table & Zero-Daemon Restraint]] (1,970 words)

## Appendices (A–C)

- [[appendix-a-epistemic-boundaries|Appendix A — Shared-Table Closing Arc & Epistemic Boundaries]]
- [[appendix-b-corridor-back-panel-notes|Appendix B — Subterranean Server Corridor Back-Panel Notes]]
- [[appendix-c-build-epub-pdf-contract|Appendix C — On-Demand Build, EPUB & PDF Pipeline Contract]]

## Ledger & Audit

- [[claims-and-evidence|Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)]]

## Release & Sync Baseline (`main` @ `14e8cf135`, `2026-12-14`)

- **Chapters & Diagrams:** Chapters `01`–`10` embed `diagram-01` through `diagram-10` from `assets/`.
- **v1.0.0 Bundle (`KNOWN`):** `releases/v1.0.0/silent-silicon-zero-daemon-v1.0.0.zip` (`80` pages, `0.1802` in spine, `spine_text_eligible: true`, `12.4302 x 9.2500` in full cover with `0.125` in bleed, `3729 x 2775` px at 300 DPI, EPUB `e89519927eaebbece1ddcd391a26ddd020c310cdc080fb9bd07322d657f08d4f`, PDF `006c7b077bfda122d91181440930b80d69114c89e20651ec99d056244dd2b996`, ZIP `sha256: 252134980152231df309a470e10e12f53950fa9632fc9d38da88ae20128435d7`), built via `scripts/build_silent_silicon.zsh` and packaged via `scripts/package_silent_silicon_v1.zsh`.
- **Verification & M4 Telemetry (`KNOWN`):** `cargo test --workspace` passed `7/7` unit tests (`cas_store`: `3`, `crystal_ledger`: `2`, `prism_core`: `2`; `0` doc-tests) in `1.175s` on `2026-12-14`; `Mac16,12` `powermetrics` active sampling (`2026-12-14 18:20:05–18:20:09` and `18:28:49–18:28:53 -0800`, P-cluster active `99.98–100.00%`, `ANE: 0 mW`) recorded `8696–8803 mW` and `8945–9585 mW` combined power, and quiescent/idle sampling (`2026-12-14 19:23:11–19:23:15 -0800`, P-cluster `0.00%`) recorded `80–136 mW` combined power (`m4_powermetrics_sample_ms`: `432.193 ms` on `2026-12-15T215527Z`).
