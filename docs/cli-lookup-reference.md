---
title: Wonderland Local CLI Lookup & Operations Reference
authority: Reference
status: active
style: aura-visual-doc-v1
source: docs/visual/out/cli-lookup-reference.svg
source_sha256: 19de6467c2800a22bd859839235f55f6a85ef660cc8c8c9db40bbbbb42953550
---

# Wonderland Local CLI Lookup & Operations Reference
- **Concepts:** help, commands, lookup, manual, reference, primitives, pillars, lexicon, evergreen, cheat-sheet, wl, tree

## Root: `wl` (Single Evergreen Entrypoint)
- **Concepts:** root, menu, router, wonderland, unified, single-command, start, tree, evergreen
- **Open interactive Evergreen root hub:** `wl`
- **Show the Evergreen command tree:** `wl help` (or `wl tree`)
- **Capture or browse daily Evergreen notes:** `wl note [text]` (wraps `wnote`, alias `wn`)
- **Print any Pillar or living form summary directly:** `wl <pillar-slug>` (e.g., `wl spark-ember`, `wl hearth-bloom`)
- **Seek by feeling, wonder, or plain-language word:** `wl <word or phrase>` (wraps `wseek`)
- **Tab-completion (`compdef`):** Press `Tab` after `wl`, `wseek`, or `wdoc` to complete subcommands, all 27 `PILLAR_LEXICON` slugs with descriptions, and `.md` writings in `$WONDERLAND_DOCS_DIR`.

## Left Limb: Wonder, Senses & Living Writings (`/Users/wonderland/Wonderland/docs/`)
- **Concepts:** search, find, discover, recall, lexicon, pillars, senses, command, docs, markdown, read, edit, index, attune, grep
- **Display all Seven Pillars and living forms:** `wl pillars` (lists all 27 entries from `_wl_lexicon_py`)
- **Interactive Spark & Pillar picker:** `wl cmd` (wraps `wcmd`, alias `wc`)
- **Semantic & directional reach lookup:** `wseek <word or wonder>`
  - **Root-to-form reach:** Searching a primary root (`spark`, `crystal`, `hearth`, `senses`, `harmony`) ranks the root first and surfaces all of its living forms (`reach:<form> <primary>`).
  - **Form-to-root reach:** Searching a specific form (`ember`, `gaze`, `bloom`, `evergreen`) ranks that form first and bridges back to its primary root (`root:<primary>`) without cross-matching sibling forms.
- **Read a living writing (supports bare stems):** `wl doc [name]` (wraps `wdoc`, alias `wd`, e.g., `wdoc cli-lookup-reference`)
- **Create, edit, index, or attune writings:** `wl edit [name]` | `wl index` | `wl attune` (routes through `wdoc`)
- **Full-text search across docs and notes:** `wfind <keyword>`
- **Tend Golden origin blueprint & treasury:** `wgolden` (alias `wg`) | `wl treasury`
- **Audit governed docs front matter & schema:** `wl audit` (wraps `scripts/start-docs-chat.sh`)

## Right Limb: Sanctuary & Crystal Flow (`WonderlandShared` & `/Volumes`)
- **Concepts:** sanctuary, crystalvault, welcome, weave, preserve, rest, flow, encrypted, storage, vault, mount, sync, backup, eject, sha256, manifest, syncthing
- **Full flow (welcome -> weave -> verify -> preserve -> rest):** `wl flow [--dry-run] [--eject]` (wraps `wsync-all`; classic alias `wl sync-all`)
- **Welcome open Sanctuary & CrystalVault:** `wl welcome` (wraps `wmount`; classic alias `wl mount`)
- **Weave writings with SHA-256 harmony:** `wl weave` (wraps `wdoc-sync`; classic alias `wl sync`)
- **Preserve treasures across attached `/Volumes`:** `wl preserve` (wraps `wbackup-ext`; classic alias `wl backup`)
- **Rest Sanctuary gently:** `wl rest` (wraps `weject`; classic alias `wl eject`)

## Seven Pillars & 27-Entry `PILLAR_LEXICON` Map

| Pillar Root | Living Forms & Sub-Concepts (`wl <slug>`) |
| :--- | :--- |
| **`spark`** | `spark-flash`, `spark-ember`, `spark-wildfire` |
| **`crystal`** | `crystal-seed`, `crystal-amber`, `crystal-vein`, `crystal-geode` |
| **`veil`** | `veil` |
| **`mesh`** | `mesh` |
| **`hearth`** | `hearth-radiance`, `hearth-guest`, `hearth-bloom` |
| **`senses`** | `senses-whisper`, `senses-gaze`, `senses-pulse`, `senses-echo`, `senses-scent` |
| **`harmony-renewal`** | `harmony-evergreen`, `harmony-spring`, `harmony-attunement`, `harmony-stillness`, `harmony-sanctuary` |

## Governance & Registry Bindings
- [KNOWN] Bound to canonical AURA SVG visual artifact `docs/visual/out/cli-lookup-reference.svg`.
- **`wl registry [--md]`**: Print `/Users/wonderland/Wonderland/images/manifest-ledger.json` (or `docs/artifacts-registry.md` with `--md`) to inspect active image baselines, retired manifests, and verified release metrics [KNOWN].
