# Steel Hardening & Recovery (pin-crystal-mesh)

- **Boundary Rule:** Keep `TaylorZone` and `shared_assets` strictly isolated from `Crystal Mesh` node membership, and never store keys or ACL secrets in plaintext files.
- **Recovery Steps:**
  1. Review `git diff skills/pin-crystal-mesh/` and `config/wonderland/zones/personal-zone.json`.
  2. Restore `skills/pin-crystal-mesh/` via `git checkout -- skills/pin-crystal-mesh/` if needed.
  3. Rebuild `dist/skills/pin-crystal-mesh.zip`.
