# Steel Hardening & Recovery (pin-lexicon)

- **Boundary Rule:** Reject deprecated `Geode` labels and `Ubuntu` guest defaults in canonical specs; flag unverified vocabulary claims as `UNKNOWN` or `PROPOSED`.
- **Recovery Steps:**
  1. Inspect working-tree changes with `git diff skills/pin-lexicon/`.
  2. Restore `skills/pin-lexicon/SKILL.md` and four-metal files via `git checkout -- skills/pin-lexicon/` if a lexicon edit introduces ambiguity.
  3. Rebuild `dist/skills/pin-lexicon.zip` after any verified edit.
