# Silver Tier — Governance & Docs `#stop` Checkpoints

- **Status:** CHECKPOINT LEDGER
- **Scope:** Point-in-time snapshots of ADR coverage, four-metal lane parity, and validator status.

## Latest Snapshot (`2026-12-27`, `main` @ `9e4a024`)
- **Validation Gate:** `KNOWN` — `cli/wl.zsh check` passes (`ok=True`, `docs=19`, `missing=0`) prior to adding `governance-docs-metals`.
- **ADRs Seeded:** `KNOWN` — `ADR-0001` (`golden-runtime`), `ADR-0002` (`crystal-mesh`), and `ADR-0003` (`crystal-spark`) committed on `main`.
- **Lanes Seeded:** `KNOWN` — `golden-runtime-metals`, `crystal-mesh-metals`, `crystal-spark-metals`, `forge-prism-metals`, and now `governance-docs-metals`.
- **Cross-Repo Style Drift Audit:** `UNKNOWN` — automated `source_sha256` front-matter binding check not yet executed in this session.
