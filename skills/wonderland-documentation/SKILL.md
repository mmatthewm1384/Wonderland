---
name: wonderland-documentation
description: "Create and maintain precise, layered, traceable Wonderland documentation."
---
# Wonderland Documentation

Use this skill to author, restructure, review, or reconcile Wonderland documentation.

## Documentation architecture

Use the canonical hierarchy:

Constitution → Operating Standard → Domain Doctrine/Standards → ADRs → Technical Specifications → Operational Runbooks → Evidence Records → Implementation Guides.

Keep each artifact at its proper level. The Operating Standard must not become a dumping ground for UI palettes, spacing, templates, AI-platform adapters, tool configuration, or runtime implementation details.

## Writing rules

  - State purpose, scope, status, authority, and relationships to other artifacts.
  - Separate normative requirements from rationale, examples, and implementation notes.
  - Use consistent terminology and stable identifiers.
  - Prefer testable statements over vague aspirations.
  - Mark unknowns and assumptions; do not fabricate implementation state.
  - Link to canonical sources rather than duplicating mutable facts.
  - Identify superseded material and preserve history when it has provenance value.
  - Keep documents understandable, recoverable, and explainable.

## Review workflow

1.  Identify the audience and artifact type.
2.  Locate governing sources and current implementation evidence.
3.  Check for contradictions, duplicate authority, and misplaced detail.
4.  Draft the smallest coherent change.
5.  Validate links, identifiers, terminology, and normative language.
6.  Record review status and verification evidence.

Wonderland's documentation ethos: conviction about principles, precision about requirements, honesty about limitations, and evidence about results.
## Boundaries & Exclusions

- Does not override higher-authority governance rules or invent unverified facts or claims.

## Inputs & Outputs

- Inputs: target documentation artifacts, governing hierarchy references, and verification evidence links.
- Outputs: structured, traceable documentation updates and review notes.

## Reference Links

- `references/documentation-reference.md`
