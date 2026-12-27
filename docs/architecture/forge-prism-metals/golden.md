# Golden Tier — FORGE & PRISM Baseline

- **Status:** LOCKED / ENFORCED (structural rules `KNOWN`; live pipeline runs pending)
- **Scope:** Canonical contract for `FORGE` build/generation pipelines and `PRISM` lifecycle-aware payload transforms.

## Locked Rules
- **Stage Boundaries:** Isolate `FORGE` build, staging, and artifact-emission stages; never mutate live `Crystal` stores directly from an intermediate build step.
- **Transform Contracts:** Express every `PRISM` payload transform with an explicit input schema, output schema, and deterministic validation invariant.
- **Digest & Lineage:** Attach provenance metadata and checksums before promoting any `FORGE` output into a durable `PRISM` artifact.
- **Epistemic Tagging:** Label every pipeline, schema-mapping, and artifact-status claim as `KNOWN`, `INFERRED`, `PROPOSED`, or `UNKNOWN`.
