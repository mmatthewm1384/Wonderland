# Golden Tier — Crystal & Spark Alignment Baseline

- **Status:** LOCKED / ENFORCED (structural rules `KNOWN`; live handoff benchmarks pending)
- **Scope:** Canonical contract between `Crystal` (persistent memory) and `Spark` (isolated micro-VM compute).

## Locked Rules
- **Memory vs. Compute Separation:** `Crystal` stores durable state and provenance; `Spark` performs isolated, ephemeral computation and never mutates durable `Crystal` records directly without explicit promotion.
- **Scoped Data Handoff:** Pass inputs into `Spark` via read-only mounts or framed `virtio-vsock` (`AF_VSOCK` port `1024`) payloads; write outputs back through validated `PRISM` artifacts.
- **Zero Implicit Persistence:** Ephemeral scratch disks inside `Spark` are discarded at shutdown; only explicitly verified outputs enter `Crystal`.
- **Epistemic Tagging:** Label every alignment, schema, and handoff claim as `KNOWN`, `INFERRED`, `PROPOSED`, or `UNKNOWN`.
