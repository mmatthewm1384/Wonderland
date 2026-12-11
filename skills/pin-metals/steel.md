# Steel Hardening & Recovery (pin-metals)

- **Boundary Rule:** Do not overwrite `golden.md` baselines with unverified `bronze.md` scratch notes without explicit promotion and verification.
- **Recovery Steps:**
  1. Check `git status -s` and `git diff skills/pin-metals/`.
  2. Roll back unintended tier edits via `git checkout -- skills/pin-metals/`.
  3. Re-run the `SKILL.md` frontmatter and flat-link audit before packaging `dist/skills/pin-metals.zip`.
