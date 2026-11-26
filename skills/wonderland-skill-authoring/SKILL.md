---
name: wonderland-skill-authoring
description: "Author modular, portable, testable skills for Gemini and other assistant environments."
---

# Wonderland Skill Authoring

Use this skill to create or revise assistant skills that are focused, portable, auditable, and easy to maintain.

## Design goals

  - One clear responsibility per skill.
  - A concise root `SKILL.md` that explains when and how to apply the skill.
  - Supporting detail in `references/` rather than bloating the entry point.
  - Explicit boundaries, preconditions, workflow, and output expectations.
  - No hidden dependencies on a particular conversation or unavailable local path.
  - No invented capabilities, approvals, or verification results.

## Package layout

Each distributable skill ZIP should contain a single top-level skill directory:

`skill-name/SKILL.md` `skill-name/references/<supporting-reference>.md`

Keep names lowercase and hyphenated. Use UTF-8 Markdown. Include only files needed to understand and apply the skill. Do not include secrets, local caches, unrelated repository content, or machine-specific absolute paths.

## Authoring workflow

1.  Define the skill's responsibility and activation conditions.
2.  Identify authoritative sources and cross-skill contracts.
3.  Draft concise, actionable instructions.
4.  Move detailed reference material into `references/`.
5.  Check terminology and consistency with sibling skills.
6.  Validate front matter, required files, and archive layout.
7.  Inspect archive contents and test extraction.
8.  Record version, provenance, and known limitations.

## Interoperability

Avoid relying on platform-specific tool names unless the skill explicitly targets that platform. Separate portable reasoning guidance from platform-specific invocation instructions. Keep each skill independently useful while referencing shared canonical concepts consistently.
## Failure & Handoffs

- On invalid structure, missing contracts, or unverified claims, fail closed and report exact defects without fabricating results.
- Hand off completed packages to verification and governance review without self-approving.

## Reference Links

- `references/skill-package-checklist.md`
