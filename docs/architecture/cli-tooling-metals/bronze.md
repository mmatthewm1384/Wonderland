# Bronze Tier — CLI Tooling & Zsh Drafts

- **Lane:** `[PIN] Wonderland — CLI Tooling & Zsh`
- **Status:** `PROPOSED` / `#update` draft (no conflict with existing lane governance)
- **Date:** 2026-12-27

## Shell Alias Boundaries (`cc`, `ll`)
- **Scope:** Local Zsh ergonomics in `~/.zshrc` (or modular Zsh config under `/Users/wonderland/.zshrc`); not required by `cli/wl.zsh` or `wl check`.
- **Definitions:**
  - `alias cc='cd ..'`
  - `alias ll='ls -la'` (prefer `ls -la` or `ls -lh` over bare `ls` for directory inspection)
- **Conflict Guard:** Verify no pre-existing function, plugin, or binary shadows `cc` or `ll` (`whence -w cc ll; typeset -f cc ll`) before reloading.
- **Epistemic Boundary:** `KNOWN` that neither `channel-zshrc-metals` nor `cli-tooling-metals` restricts these aliases, and `~/.zshrc:48-49` defines `cc` and `ll` as aliases without shadowing (`whence -w cc ll` verified); `UNKNOWN` whether future plugin updates re-introduce shadowing until re-checked.

## Verification
- Confirm `which cc ll` and `alias cc ll` resolve cleanly after `source ~/.zshrc`.
- Re-run `./cli/wl.zsh check --warnings --json` to verify docs/lane invariants remain unaffected.

## Rollback
- Remove the `cc` and `ll` alias lines from `~/.zshrc` (or restore from dotfiles/backup) and run `source ~/.zshrc`.
