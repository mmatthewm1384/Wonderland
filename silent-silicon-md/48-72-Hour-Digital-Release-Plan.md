title: "48-72 Hour Digital Edition Release Plan (EPUB / PDF)"
epistemic_status: PARTIAL \# KNOWN \| INFERRED \| PROPOSED \| UNKNOWN
source_type: spec \# hardware-test \| benchmark \| spec \| code-path \|
reference tags:

- book/silent-silicon

- book/release-plan

# 48–72 Hour Digital Edition Release Plan (EPUB / PDF)

## Summary

Actionable execution schedule for shipping a tight digital edition
(**EPUB** and **PDF**) of *Silent Silicon: Zero-Daemon Systems on Apple
Silicon* within **48–72 hours** on an Apple M4 MacBook Air (macOS 27.0,
Zsh), before committing to paperback layout and final diagrams.

## Constraints & Boundary Conditions

- **Target Hardware & Toolchain (KNOWN):** Apple M4 MacBook Air running
  macOS 27.0, Zsh shell, Rust/Python/Swift toolchains, and pandoc on
  demand with zero background build daemons, staging chapters 01–09 and
  00-MOC-V3 alongside architecture-decisions, benchmarks-and-traces,
  and claims-and-evidence.

- **Measured Word Counts & Staged Exports (KNOWN):** As of Dec 1 09:21,
  wordcount_audit.py across chapters 01–09 records 20,928 total words,
  20,813 non-code prose words, and 115 code/diff tokens in
  build/manuscript-compiled.md, with exports staged at
  exports/silent-silicon-zero-daemon.epub (72K, SHA-256
  2c6132ce367840cbefc8783d08a12f4a943cfbc73833c539831ef26217e9187b)
  and exports/silent-silicon-zero-daemon.pdf (266K, SHA-256
  95272cb8739a276314f37e99b9734ed7c49a524f790744513acb01ee72fcd8b7).

- **Scope Discipline (PROPOSED):** Ship the complete 9-chapter V3
  digital edition (EPUB and PDF) in 48–72 hours using text/ASCII
  diagrams and verified on-demand Pandoc output; defer print/paperback
  bleed/margin tuning and heavy custom illustrations until digital
  release validation is complete.

- **Open Benchmarks (UNKNOWN):** Unexecuted M4 benchmark numbers remain
  labeled UNKNOWN rather than fabricated.

## 48–72 Hour Execution Schedule

### Hours 0–18: Manuscript Lock & Obsidian Cleanup Pass

- Pull the five drafted chapter files (01 through 09) and 00-MOC-V3 into
  a clean local staging directory in Zsh.

- Standardize YAML frontmatter across all chapters (title, chapter,
  part, status, word_count, tags) and verify consistent terminology
  (KNOWN, INFERRED, PROPOSED, UNKNOWN, zero-daemon on-demand invocation,
  vfkit + slim Debian ARM64 guests, SPSC Acquire/Release ordering,
  SHA-256/BLAKE3 Merkle-DAG lineage, and 1440-minute default TTL
  prompts).

- Strip or convert Obsidian-specific syntax (\[\[wikilinks]] and \>
  \[!callout\] blocks) into standard Markdown/text so Pandoc and
  e-readers render cleanly without broken links.

### Hours 18–36: Code, Command & Verification Audit

- Audit every command, path, flag, and concurrency/storage claim across
  Chapters 01–09 for precision and clarity.

- Confirm every verification and rollback section has a read-only
  inspection step first, explicit failure modes, and non-destructive
  recovery steps.

- Ensure any unmeasured performance numbers stay explicitly marked as
  UNKNOWN rather than guessed.

### Hours 36–54: EPUB & PDF Compilation + Visual QA

- Assemble chapters in strict numeric sequence (01 through 09) with
  metadata (title, author: Matthew Mahaney, language: en-US, AURA
  \#B00040 / \#05070A accent styling where supported).

- Export both **EPUB** (flowable digital reading) and **PDF**
  (fixed-page technical reading) into an exports/ staging folder.

- Inspect rendered pages and e-reader views for code-block line
  wrapping, table column fit, heading hierarchy, and orphan headings.

### Hours 54–72: Pre-Flight Check, Packaging & Release

- Run a final read-only checklist verifying file integrity,
  checksums/digests, clean exports/ artifacts, and zero stray
  temporary/scratch files.

- Package and publish the EPUB and PDF digital edition to your chosen
  distribution/sales channel.

- Log next-stage paperback & diagram work (PROPOSED) as a separate
  post-release phase so scope creep does not delay the digital ship.

## Verification & Rollback

- **Pre-Release Verification (PROPOSED):** Inspect generated exports/
  files (EPUB and PDF) end-to-end—checking table of contents order, code
  formatting, and page/flow readability—and verify workspace cleanliness
  with read-only checks (ls, shasum / b2sum or digest checks).

- **Failure Mode — Broken Formatting, Missing Metadata, or Bad Export:**
  If EPUB/PDF rendering mangles tables, code blocks, or chapter order,
  halt release immediately and inspect the intermediate compiled
  Markdown and export logs before overwriting output files.

- **Rollback / Recovery Path:** Discard failed export artifacts from
  exports/ while keeping source chapter Markdown files intact, fix the
  source formatting or compiler flags, re-run compilation, and re-verify
  before publishing.

## Linked Chapters & Notes

- \[\[00-MOC-V3\|00-MOC-V3]]

- \[\[01-zero-daemon-premise\|01 — The Zero-Daemon Premise]]

- \[\[02-vfkit-arm64-microvms\|02 — vfkit & Ephemeral ARM64
  Micro-VMs]]

- \[\[03-spsc-arm64-barriers\|03 — SPSC Rings & ARM64 Acquire/Release
  Barriers]]

- \[\[04-merkle-dag-and-ttls\|04 — Merkle-DAG Ledgers, TTLs & Sovereign
  Vaults]]

- \[\[05-verification-and-recovery\|05 — Reproducible Verification &
  Clean Rollback]]

- \[\[06-guest-host-transports-ffi-tty\|06 — Guest-Host Transports,
  FFI & Raw TTY Sessions]]

- \[\[07-zero-trust-federation-sync\|07 — Zero-Trust Federation &
  Offline-First Sync Boundaries]]

- \[\[08-secret-hygiene-keychain-profiles\|08 — Secret Hygiene,
  Keychain Isolation & Configuration Profiles]]

- \[\[09-terminal-ergonomics-cleanup-harnesses\|09 — Terminal
  Ergonomics, Shell Workflows & Safe Cleanup Harnesses]]

- \[\[claims-and-evidence\|Evidence Ledger (KNOWN / INFERRED / PROPOSED
  / UNKNOWN)]]

## v1.0.0 Release & 2026-12-14 Alignment Status (`KNOWN`)

- **Shipped v1.0.0 Bundle:** `releases/v1.0.0/silent-silicon-zero-daemon-v1.0.0.zip` (`80` pages, `0.1802` in spine, `spine_text_eligible: true`, `12.4302 x 9.2500` in full cover with `0.125` in bleed, `3729 x 2775` px at 300 DPI, EPUB `e89519927eaebbece1ddcd391a26ddd020c310cdc080fb9bd07322d657f08d4f`, PDF `006c7b077bfda122d91181440930b80d69114c89e20651ec99d056244dd2b996`, ZIP `sha256: 252134980152231df309a470e10e12f53950fa9632fc9d38da88ae20128435d7`) and unpacked `silent-silicon-zero-daemon.epub` / `silent-silicon-zero-daemon.pdf` / `kdp-cover-spec.json` verified via `SHA256SUMS` using `scripts/build_silent_silicon.zsh` and `scripts/package_silent_silicon_v1.zsh`.
- **Chapters & Today's Sync:** All ten chapters (`01`–`10`) embed `diagram-01` through `diagram-10` and align with `2026-12-14` updates (`scripts/import_from_drive.py`, `cli/wimport.zsh`, `golden-debian-trixie-0.1.3` configs, and `wonderland-spark` / `AURAPalette` changes on `main` @ `14e8cf135`).
- **Verification & M4 Telemetry (`KNOWN`):** `cargo test --workspace` passed `7/7` unit tests (`cas_store`: `3`, `crystal_ledger`: `2`, `prism_core`: `2`; `0` doc-tests) in `1.175s` on `2026-12-14`, and `Mac16,12` `powermetrics` active sampling (`2026-12-14 18:20:05–18:20:09` and `18:28:49–18:28:53 -0800`, P-cluster active `99.98–100.00%`, `ANE: 0 mW`) recorded `8696–8803 mW` and `8945–9585 mW` combined power (idle baseline `80–136 mW` recorded on `2026-12-14 19:23:11–19:23:15 -0800`; `virtio_vsock_active_rtt` remains `UNKNOWN` after `KLuvvD` / `PZNJff`).
