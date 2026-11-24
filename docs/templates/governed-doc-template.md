---
Title: <Document Title>
Stable ID: <DOC-TIER-###>
Status: Draft
Version: 0.1.0
Owner/Authority: Matthew Mahaney (Wonderland Architecture)
Created: 2026-11-23
Updated: 2026-11-23
Governing Links:
  - images/debian-golden/out/golden-debian-trixie-0.1.0.img.sha256
  - vaults/daemonless-machine/reference-harness/Makefile
---

* **Concepts:** template, scaffold, governed, doc-template, new-doc, boilerplate, standard, front-matter

## 1. Purpose, Scope, and Authority

- **Purpose:** State what this artifact governs or documents.
- **Scope:** Define in-scope systems, artifacts, and boundaries; state explicit out-of-scope items.
- **Authority Tier:** Identify where this artifact sits in the hierarchy (`Constitution` -> `Operating Standard` -> `Domain Standards` -> `Policies` -> `ADRs` -> `Technical Specifications` -> `Operational Runbooks` -> `Evidence Records` -> `Implementation Guides`).

## 2. Normative Requirements

- **MUST / MUST NOT:** State binding rules here.
- **SHOULD / MAY:** State recommended or optional behavior here.
- **Immutable Baseline Rule:** Treat verified golden artifacts as read-only inputs; branch disposable clones or overlays rather than mutating source artifacts in place.

## 3. Epistemic Status & Evidence

- **KNOWN:** Facts directly verified by executed commands or inspected files.
- **INFERRED:** Conclusions logically derived from known facts.
- **PROPOSED:** Recommended designs or changes not yet verified.
- **UNKNOWN:** Unchecked or missing facts.

## 4. Non-Normative Rationale, Examples, and Recovery

- **Rationale & Examples:** Explain design trade-offs and concrete usage examples separately from normative requirements.
- **Recovery / Rollback:** Document how to revert or recover cleanly if an operation fails.
