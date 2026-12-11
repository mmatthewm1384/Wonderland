---
name: pin-lexicon
description: All Wonderland [PIN] lexicon terms, #xxxxx token conventions, and inline #good marking rules for [PIN] chat skills. Use when working with #lexicon, #words, #good, or [PIN] vocabulary.
license: Proprietary
metadata:
  owner: wonderland
  scope: pin-skills-only
  role: lexicon
---

# pin-lexicon

Maintain the controlled Wonderland vocabulary, unspaced `#xxxxx` tokens, and inline `#good` decision markers across `[PIN]` chat lanes.

## When to Use

- Defining, checking, or extracting Wonderland canonical terms (`Crystal`, `Gem`, `Spark`, `Crystal Mesh`, `Node`, `Veil`, `PRISM`, `FORGE`, `ATLAS`, `AURA`).
- Working with `#lexicon`, `#words`, or inline `#good` markers in `[PIN]` chats.
- Extracting `#words` (`#xxxxx`) and `XXXXX` vocabulary terms from pasted `~/.zshrc` or `cli/wl.zsh` snippets.

## Steps

1. Enforce canonical naming: use `Gem` (never `Geode`), `Spark` on `Debian Slim` (never `Ubuntu`), and AURA hex tokens (`#05070A` base, `#B00040` focal accent, `#AA00FF` violet, `#00F0FF` blue/cyan, `#00FF66` green).
2. Enforce unspaced `#xxxxx` syntax for all `#word` tokens (never `# xxxxx`), using lowercase letters after `#`.
3. When `~/.zshrc` or `cli/wl.zsh` snippets are pasted, extract observed functions, mounts, and helpers into `#words` (`#xxxxx`) and `XXXXX` terms tagged `KNOWN`, leaving unpasted sections marked `UNKNOWN`.
4. Separate `KNOWN`, `INFERRED`, `PROPOSED`, and `UNKNOWN` claims explicitly.

## Gotchas

- Never use relative file paths reaching across separate skill directories.
- Never claim unpasted `.zshrc` or local workspace files were inspected.
