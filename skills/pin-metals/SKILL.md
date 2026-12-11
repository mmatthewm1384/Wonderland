---
name: pin-metals
description: Consolidated Golden, Silver, Bronze, and Steel maturity tiers for [PIN] skills. Use when working with #gold, #silver, #bronze, #steel, or tier promotion and checkpoint rules.
license: Proprietary
metadata:
  owner: wonderland
  scope: pin-tiers
  tiers: "golden,silver,bronze,steel"
---

# pin-metals

Govern the four maturity and importance tiers (`Golden`, `Silver`, `Bronze`, `Steel`) across Wonderland `[PIN]` chat skills.

## When to Use

- Promoting or tagging rules with `#gold`, `#silver`, `#bronze`, or `#steel`.
- Coordinating `#update` (Bronze-tier working state in the active skill) and `#stop` (Silver-tier checkpoint sync across existing pinned skills).

## Steps

1. Classify items strictly by tier:
   - **Golden (`#gold`):** Highest-priority locked rules, canonical baselines, and verified invariants.
   - **Silver (`#silver` / `#stop`):** Organized domain state, canonical lane mappings, and structured reference contracts.
   - **Bronze (`#bronze` / `#update`):** Active in-flight drafts, working helpers, and session notes inside the active skill.
   - **Steel (`#steel`):** Raw, undeveloped future ideas and backlog captures below `Bronze`.
2. Keep `#update` scoped to Bronze state in the current skill only; use `#stop` for Silver-tier cross-lane checkpoints across existing skills.
3. Label epistemic state (`KNOWN`, `INFERRED`, `PROPOSED`, `UNKNOWN`) alongside tier tags.

## Gotchas

- Never claim Silver-tier files in uncreated `[PIN]` skills were updated during `#stop`.
- Never use cross-skill relative file links; reference sibling skills by skill name or `#xxxxx` token.
