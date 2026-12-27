# Golden Tier — Governance & Docs Baseline

- **Lane:** `[PIN] Wonderland — Governance & Docs`

- **Status:** LOCKED / ENFORCED (structural rules `KNOWN`; ongoing audits tracked in `silver.md`)
- **Scope:** Canonical rules for Architecture Decision Records (`adr/`), four-metal lane docs, epistemic tagging, and policy audits across `/Users/wonderland/Wonderland`.

## Locked Rules
- **Four-Metal Hierarchy:** Maintain `golden.md` (locked rules), `silver.md` (`#stop` checkpoints), `bronze.md` (`#update` drafts), and `steel.md` (deferred backlog) in every `[PIN]` lane directory under `docs/architecture/`.
- **ADR Gate:** Record consequential architectural, boundary, or baseline changes as numbered ADRs under `adr/` with explicit Context, Decision, Alternatives Considered, Blast Radius, Verification, and Rollback sections.
- **Epistemic Tagging:** Label every claim, baseline status, and verification result as `KNOWN`, `INFERRED`, `PROPOSED`, or `UNKNOWN`; never promote unverified drafts into `golden.md` or `silver.md`.
- **Automated Layout Validation:** Keep `cli/wl.zsh check` (`cli/py/validate_layout.py`) green with zero `ERROR` or `WARN` findings before committing documentation changes.
