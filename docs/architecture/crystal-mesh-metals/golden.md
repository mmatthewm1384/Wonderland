# Golden Tier — Crystal Mesh Baseline

- **Status:** LOCKED / ENFORCED (structural rules `KNOWN`; live peer keys pending)
- **Scope:** Canonical rules for `Crystal Mesh` topology, node identity, and zone isolation.

## Locked Rules
- **Transport Baseline:** Standardize peer-to-peer mesh transport on WireGuard (`mesh/wireguard`) with explicit cert/key rotation; keep legacy tunnel dependencies isolated or deprecated.
- **Zone Boundaries:** Enforce access boundaries via schema-validated manifests under `mesh/zones/`; reject implicit cross-zone reads or writes.
- **Path Normalization:** Normalize synced paths consistently across macOS and Linux nodes before persisting Crystal or Gem metadata.
- **Epistemic Tagging:** Label every topology, peer, and key-rotation claim as `KNOWN`, `INFERRED`, `PROPOSED`, or `UNKNOWN`.
