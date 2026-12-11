# Steel Hardening & Recovery (pin-crystal-spark)

- **Boundary Rule:** Keep guest/host `AF_VSOCK` and `Veil` isolation boundaries explicit; never treat missing local RootFS images as a pass when running full micro-VM integration tests.
- **Recovery Steps:**
  1. Inspect `git diff skills/pin-crystal-spark/` and recent commits (`git log -n 3 --oneline`).
  2. Restore `skills/pin-crystal-spark/` via `git checkout -- skills/pin-crystal-spark/` if baseline notes drift.
  3. Rebuild `dist/skills/pin-crystal-spark.zip` after updating notes.
