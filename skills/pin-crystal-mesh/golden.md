# Golden Baseline (pin-crystal-mesh)

- **KNOWN:** `Crystal Mesh` governs node identity, federation boundaries, and peer synchronization across Wonderland nodes, using schema-validated zone manifests (`config/wonderland/zones/personal-zone.json`) and custom Tailscale ACL rules with `TaylorZone` (`shared_assets` via Syncthing).
- **KNOWN:** Taylor was explicitly removed from the Crystal Mesh node list while `TaylorZone` and `shared_assets` remain separate peer storage/sync boundaries.
- **UNKNOWN:** Live reachability and ACL rule state of remote mesh peers at this moment.
