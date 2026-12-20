# Chapter 2 — Node & CLI: Routing Without Looking Glass Drift

> Epistemic Anchor: `KNOWN` for `cli/wl.zsh` syntax and worktree paths; `PROPOSED` for unmerged subcommand expansions; `UNKNOWN` for live guest transport timings.

## 2.1 Why the Rabbit Hole Uses Worktrees (~750 words)
<!-- Diagram: ../assets/diagrams/fig-02-worktree-map.svg -->
- Branch isolation: `chore/wonderland-7ch-rebuild` decoupled from `silent-silicon-v1.0.0-r2`.
- Isolating `/private/tmp/wonderland-rebuild` and `/private/tmp/wonderland-7ch-rebuild`.
- `AUTO_CD` ergonomics (`cd wonderland` -> `/Users/wonderland/Wonderland`).

## 2.2 Inside `wl()` Dispatch and the `book)` Arm (~1,350 words)
<!-- Diagram: ../assets/diagrams/fig-02-wl-dispatch.svg -->
- Subcommand grammar: `synthesize`, `audit`, `stage`, `forge`, `press`, `bundle`, `receipt`.
- Precedence traps and why fallback errors (`No matching route, pillar, or doc found`) must be audited after edits.
- `zsh -n` static checks and idempotent Python injection rules.

## 2.3 Budget Audits and the `pdfinfo` 151–199p Gate (~1,300 words)
<!-- Diagram: ../assets/diagrams/fig-02-press-gate.svg -->
- Running `tools/python/audit_book_budget.py` inside `wl book audit`.
- Enforcing the `151–199` page band (`~176p` target) before `wl book bundle` hashes exports.
- Fail-closed exits on missing `SHA256SUMS` or empty PDFs.

## 2.4 Relative Receipt Derivation and `wl-forge-core` (~1,200 words)
- Stripping `${wt%/}/` from `receipt_file` so `WL_BOOK_WORKTREE` overrides stay portable.
- Verifying digest entries in `release-receipt.json` against disk state.

## 2.5 Worked Failure Modes, Rollback & Checklist Sync (~1,400 words)
- Reverting a bad `cli/wl.zsh` injection cleanly.
- Mapping Ch. 2 verification to Pre-Release Checklist items #3 and #4.
