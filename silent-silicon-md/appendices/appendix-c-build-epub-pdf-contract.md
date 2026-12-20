---
title: "Appendix C — On-Demand Build, EPUB & PDF Pipeline Contract"
appendix: C
status: draft
epistemic_status: PARTIAL
benchmark_sync: V12
tags:
  - book/silent-silicon
  - book/appendix
  - book/build-pipeline
---

# Appendix C — On-Demand Build, EPUB & PDF Pipeline Contract

## Contract Scope

This contract governs on-demand compilation of *Silent Silicon: Zero-Daemon Systems on Apple Silicon* into `exports/silent-silicon-zero-daemon.epub` and `exports/silent-silicon-zero-daemon.pdf` on Apple Silicon (`macOS 27.0`, Zsh) without persistent background daemons.

## Pipeline Rules

1. **Strictly On-Demand Execution:** Builds run explicitly via `build_silent_silicon.zsh` (or `scripts/build_silent_silicon.zsh`) and exit cleanly; no background watcher or daemon service is started or required.
2. **Deterministic Staging & Audit:** The build script validates required chapter files, strips YAML frontmatter and normalizes wikilinks when assembling compiled Markdown, audits word counts, and writes staged output under `build/` before rendering `exports/`.
3. **EPUB & PDF Generation:** Pandoc (`--toc`, `--toc-depth=3`, `--syntax-highlighting=idiomatic`, plus optional `metadata.yaml` and `aura-epub.css`) produces `exports/silent-silicon-zero-daemon.epub`, and a detected PDF engine (`weasyprint` or `tectonic`) produces `exports/silent-silicon-zero-daemon.pdf`.
4. **SHA-256 Digest & Evidence Integrity:** Every build emits `shasum -a 256` digests for generated `exports/` artifacts and preserves explicit `KNOWN` vs. `UNKNOWN` labels rather than fabricating unexecuted V4/V5 metrics.

## On-Demand Build Verification Command

```zsh
set -euo pipefail

BOOK_ROOT="${1:-/Users/Wonderland/wonderland/silent-silicon-md}"
ls -lh "$BOOK_ROOT/exports"
shasum -a 256 "$BOOK_ROOT/exports/silent-silicon-zero-daemon.epub" "$BOOK_ROOT/exports/silent-silicon-zero-daemon.pdf"
```
