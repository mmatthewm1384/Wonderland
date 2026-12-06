---
title: "Silent Silicon Link, Word-Count & Benchmark Staging Audit (Chapters 01–09)"
epistemic_status: PROPOSED
source_type: spec
tags:
  - book/silent-silicon
  - book/audit
---

# Silent Silicon Link, Word-Count & Benchmark Staging Audit (Chapters 01–09)

## Current State & Constraints

- **Target Hardware & Toolchain (KNOWN):** Apple M4 MacBook Air (macOS 27.0), Zsh, `python3`, `pandoc`, optional PDF engines (`weasyprint` or `tectonic`), and Drive folder `Wonderland / Silent Silicon - Zero-Daemon Systems on Apple Silicon`.
- **Current Chapter Word Counts (KNOWN):** Normalized body word counts across Chapters 01–09 are `2,115, 2,282, 2,552, 2,350, 2,237, 2,262, 2,117, 2,070, 2,154` (`20,139` total chapter body words).
- **Promoted Benchmark Baseline (KNOWN):** V4/V5 runs (`20261201T231403Z` and `20261201T231232Z`) and `/Volumes/T7_VAULT_HOT` 256 MiB cold remount read (`6893 ms`) are logged in `benchmarks-and-traces.md` and `claims-and-evidence.md`.
- **Open Measurements (UNKNOWN):** Post-normalization prose vs. code/diff word counts across the updated Chapters 01–09, Pandoc EPUB/PDF compile durations on M4 hardware, and remaining tail-latency / power / full-corpus throughput measurements remain `UNKNOWN` until executed locally.

## 1. Link & MOC Audit Checklist (PROPOSED)

- **Active Index Target:** Confirm all new or revised references point to [[00-MOC-V3|Map of Content (V3)]] and `pandoc-epub-pdf-build-setup-V3` rather than stale V1/V2 artifacts.
- **Cross-Chapter Links:** Verify every `[[...]]` target in Chapters 01–09 matches the flat chapter filenames and headings in `silent-silicon-md`.
- **Research Note Targets:** Confirm links to [[architecture-decisions|Architecture Decisions (ADRs)]], [[benchmarks-and-traces|Benchmarks, Traces & Hardware Notes]], and [[claims-and-evidence|Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)]] exist and stay synchronized.

## 2. Word-Count & Build Audit Procedure (PROPOSED)

1. Run `scripts/build_silent_silicon.zsh /Users/Wonderland/wonderland` (or target staging root) on demand from Zsh to strip YAML frontmatter, normalize `[[wikilinks]]`, and print per-chapter total vs. prose word counts against the 2500-word chapter target.
2. Inspect `build/manuscript-compiled.md` for leftover `[[` or `]]` syntax, unclosed code fences, or missing section headings.
3. Build `exports/silent-silicon-zero-daemon.epub` (and PDF if `weasyprint` or `tectonic` is installed), inspect `ls -lh exports/`, and record `shasum -a 256` digests.

## 3. Open M4 Benchmark Queue (UNKNOWN -> KNOWN)

- `vfkit` micro-VM boot-to-ready and clean teardown timing across Debian `trixie-slim` / `bookworm-slim` ARM64 configurations.
- `virtio-vsock` round-trip latency and `virtio-fs` transfer throughput on M4 (macOS 27.0).
- Raw-TTY (`termios`) session attach/detach behavior and restoration on normal exit, interrupt, and error paths.
- Offline/online peer sync reconciliation timing and Keychain lookup / `.mobileconfig` profile verification latency.
- Full 9-chapter Pandoc EPUB/PDF build duration on the M4 MacBook Air.

## V3 Export & Normalized Word-Count Ledger

- **Normalized Chapter 01–09 Body Total (KNOWN):** `20,139` words (`2,115, 2,282, 2,552, 2,350, 2,237, 2,262, 2,117, 2,070, 2,154`)
  - `01-zero-daemon-premise.md`: `2115` words
  - `02-vfkit-arm64-microvms.md`: `2282` words
  - `03-spsc-arm64-barriers.md`: `2552` words
  - `04-merkle-dag-and-ttls.md`: `2350` words
  - `05-verification-and-recovery.md`: `2237` words
  - `06-guest-host-transports-ffi-tty.md`: `2262` words
  - `07-zero-trust-federation-sync.md`: `2117` words
  - `08-secret-hygiene-keychain-profiles.md`: `2070` words
  - `09-terminal-ergonomics-cleanup-harnesses.md`: `2154` words
- **V3 EPUB Artifact (KNOWN):** `exports/silent-silicon-zero-daemon.epub` (`59,659` bytes, `sha256: 07bfee532eb146fa99d15d35d5167afbe7fbdd6c0cff831e003a21959176433b`)
- **V3 PDF Artifact (KNOWN):** `exports/silent-silicon-zero-daemon.pdf` (`236,908` bytes, `sha256: ce393621292619ab8fea2d261810442e0cd649be41eabe83e92f4e323c6e21ff`)

## Prose vs. Code-Block Word Counts (Chapters 01–09)

- **Totals (KNOWN):** `20,139` prose words, `0` fenced code words, `20,139` combined body words
  - `01-zero-daemon-premise.md`: `2115` prose / `0` code (`2115` total)
  - `02-vfkit-arm64-microvms.md`: `2282` prose / `0` code (`2282` total)
  - `03-spsc-arm64-barriers.md`: `2552` prose / `0` code (`2552` total)
  - `04-merkle-dag-and-ttls.md`: `2350` prose / `0` code (`2350` total)
  - `05-verification-and-recovery.md`: `2237` prose / `0` code (`2237` total)
  - `06-guest-host-transports-ffi-tty.md`: `2262` prose / `0` code (`2262` total)
  - `07-zero-trust-federation-sync.md`: `2117` prose / `0` code (`2117` total)
  - `08-secret-hygiene-keychain-profiles.md`: `2070` prose / `0` code (`2070` total)
  - `09-terminal-ergonomics-cleanup-harnesses.md`: `2154` prose / `0` code (`2154` total)
