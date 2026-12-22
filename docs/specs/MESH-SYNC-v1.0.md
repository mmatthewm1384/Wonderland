# MESH-SYNC-v1.0 (WireGuard + Local-CA mTLS Transport Contract)

## 1. Layer Stack
- **Transport (Layer 3):** Direct WireGuard (`wg0`, subnet `10.77.0.0/24`, port `51820`). Static peer public keys, explicit `AllowedIPs` per node, zero SaaS relays.
- **Identity & Auth (Layer 7):** Local-CA mTLS (`mesh/ca/root/`, offline Ed25519 root). Leaf certs carry 7d TTL, `serverAuth` + `clientAuth`, and SANs matching `<node>.mesh.wonderland.local` + WireGuard IP. Any leaked WireGuard key alone fails closed at mTLS handshake.
- **Data Replication:** Syncthing bound strictly to `tcp://<WG_IP>:22000` with global discovery, local discovery, relays, NAT traversal, and usage reporting disabled.
- **Optional Control Plane:** Headscale is out of scope unless roaming clients or symmetric NATs break static WireGuard endpoints; even then, local-CA mTLS remains mandatory.

## 2. Offline Queue & Conflict Resolution
- **Partition Behavior:** Nodes queue staged artifacts locally during tunnel loss without blocking local `Spark` or `Amber` sessions.
- **Reconciliation Order:** Deterministic merge by `(parent_root_hash, logical_clock, node_id)`.
- **Conflict Handling:** Divergent heads never auto-overwrite a `Gem`; conflicts fork as `CANDIDATE` items in staging for human resolution and `Veil` re-gating.
- **Boundary Rule:** Syncthing replicates staged blobs only—direct writes into `Crystal` remain prohibited.
