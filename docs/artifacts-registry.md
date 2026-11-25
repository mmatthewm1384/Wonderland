---
title: Wonderland Canonical Artifacts & Release Registry
authority: Reference
status: active
style: aura-visual-doc-v1
source: docs/visual/out/artifacts-registry.svg
source_sha256: db02c67d866c3dfb647614f767703097da97eb5ecde39990282dee0d5033db2c
---

# Wonderland Canonical Artifacts & Release Registry
- **Concepts:** registry, artifacts, images, checksums, sha256, trixie, bookworm, daemonless, releases, lookup, ledger

## Machine-Readable Ledger
- **Canonical Ledger Path:** `/Users/Wonderland/wonderland/images/manifest-ledger.json` stores active micro-VM baselines, retired candidate manifests, and verified release tags in one deterministic JSON file [KNOWN].

## Active Micro-VM Baselines
- **`golden-debian-trixie-0.1.0` (`6.12.118+deb13-arm64`):** Canonical ARM64 Debian Trixie rootfs (`/Users/Wonderland/wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img`, `1.0G`) and tarball (`golden-debian-trixie-0.1.0.tar`, `39M`), verified against `.img.sha256` and `.sha256` manifests [KNOWN].

## Retired & Archived Candidates
- **`vm-candidate-20261116-01` (`debian-bookworm`):** Superseded by `golden-debian-trixie-0.1.0` on `2026-11-25`; `4.0G` rootfs, `34M` `initrd.img`, and `31M` `vmlinuz` purged while `build-manifest.txt` and `checksums.sha256` remain archived in `/Users/Wonderland/wonderland/images/spark-debian/build/archived-manifests/vm-candidate-20261116-01/` [KNOWN].

## Verified Releases & Latency Baselines
- **The Daemonless Machine (`v1.0.1`, commit `5704e5e`):** Sub-second `vfkit` micro-VM execution enforced by `policies/default-contract.json` (`max_execution_ms = 850`), verified across 10 consecutive cold-boot runs (`min = 514 ms`, `p50 = 555 ms`, `p99 = 576 ms`, `mean = 551.5 ms`, `10 / 10` bit-identical `output_digest` and zero host residue) [KNOWN].
- **Compiled Manuscript Artifacts (`v1.0.1`):** Unified Markdown, self-contained HTML (`236K`), and PDF (`164K`) in `/Users/Wonderland/wonderland/vaults/daemonless-machine/artifacts/compiled/`, verified via `.sha256` manifests [KNOWN].
