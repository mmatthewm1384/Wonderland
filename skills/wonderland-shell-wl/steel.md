# Steel Hardening & Recovery (wonderland-shell-wl)

- **Boundary Rule:** Never install persistent background daemons or `launchd` watchers for routine `wl` or `rclone` operations; keep secrets out of plaintext shell files.
- **Recovery Steps:**
  1. Audit shell changes with `git diff skills/wonderland-shell-wl/`.
  2. Revert unintended edits via `git checkout -- skills/wonderland-shell-wl/` and open a fresh Zsh shell (`exec zsh -l`) to clear temporary functions.
  3. Rebuild `dist/skills/wonderland-shell-wl.zip` once verified.
