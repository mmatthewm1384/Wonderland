# SEED-GEM-VEIN-VEIL-v1.0 (Positive Redesign + Promotion Gates)

## Core Primitives
- **Seed (reusable Spark design):** Blueprint for spinning up isolated Spark compute.
  - **Amber Seed:** Exploration/selection over forced decisions. Dissolves cleanly by default when finished unless you explicitly opt in to keep or promote it.
  - **Golden Seed:** Complete, proven artifact (digest-pinned, reproducible), not just a setup script.
  - **Experimental Seed:** Chosen tools plus an optional plan for exploratory work.
- **Gem (kept value):** Replaces *Geode* for distilled, kept value inside `Crystal`. No implicit default hint—value becomes a Gem only via explicit promotion.
- **Vein (indexed map/diagram):** Structured visual or structural index used for fresh insight, lineage tracing, and verification.
- **Encryption as safety:** WireGuard + local-CA mTLS protect shared space and offline-first continuity so privacy and recoverability are calm defaults.

## Amber Dissolution vs. Veil Promotion (`CANDIDATE` -> `PROMOTED`)

| Lifecycle Event | Amber Default | Explicit Promotion to Gem (`Crystal`) |
| :--- | :--- | :--- |
| Session ends / `wl spark down` | Clean dissolution (ephemeral scratch discarded) | Requires passing all 6 `Veil` gates |
| Fallback SSH (`22222`) session | Marked `NON_PROVENANCE`, allowed for diagnostics | Blocked from promotion (`can_write_crystal = false`) |
| Staging artifact in `cas-store` | Subject to 1440m TTL expiry | Persisted only after `PROMOTED` state |

## Six Veil Promotion Gates
1. **Transport Attestation:** Originated from attested runtime (`vsock` or verified host build), never `NON_PROVENANCE` fallback.
2. **Bounded Integrity:** Payload and frames passed size caps (e.g., `MAX_VSOCK_FRAME_BYTES = 1 MiB`) and checksum validation.
3. **Lineage Verification:** Parent root resolves in `crystal-ledger` with intact manifest lineage.
4. **PRISM Lifecycle Approval:** Explicit lifecycle gate passed inside `prism-core` (ephemeral boundary respected at `< 1440m`).
5. **Human Opt-In (Amber -> Gem):** Deliberate user promotion command—no silent auto-promotion from exploratory runs.
6. **Provenance Signature:** Signed receipt/metadata recorded alongside the resulting `Gem` or `Golden Seed`.
