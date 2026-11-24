---
Title: Make Debian Trixie Image an Immutable Golden Starting Point
Stable ID: ADR-001-GOLDEN-DEBIAN-TRIXIE
Status: Accepted
Version: 0.1.0
Owner/Authority: Matthew Mahaney (Wonderland Architecture)
Created: 2026-11-23
Updated: 2026-11-23
Governing Links:
  - images/debian-golden/out/golden-debian-trixie-0.1.0.img.sha256
  - images/debian-golden/out/golden-debian-trixie-0.1.0.manifest.json
  - images/debian-golden/out/golden-debian-trixie-0.1.0-custom-files.manifest.json
  - vaults/daemonless-machine/reference-harness/Makefile
---

* **Concepts:** adr, decision, debian, trixie, immutable, baseline, rootfs, image, golden, vm, micro-vm, linux, arm64

## 1. Context, Scope, and Authority

- **Context:** Wonderland runs ARM64 Linux micro-VMs and container/harness workloads across Apple M4 macOS (`vfkit`, `nerdctl`, Colima `orbit`) and requires a single, verified Debian starting point (`wonderland/golden-debian:0.1.0`, `trixie`, `linux/arm64`) that is guaranteed to be true and never mutated in place during testing or execution.
- **Scope:** Governs `/Users/Wonderland/wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img` (`1.0G` raw `ext4` image, SHA-256 `4fe3b56eb5df40f8f433217d3f2491193aa1d4d954c542edbea2b231e67b0e58`) and its companion artifacts (`golden-debian-trixie-0.1.0.tar`, `golden-debian-trixie-0.1.0.manifest.json`, and `golden-debian-trixie-0.1.0-custom-files.manifest.json`). Other Linux distributions, alternative Debian suites, or custom builds remain out of scope unless explicitly requested.
- **Authority Tier:** Architecture Decision Record (ADR), subordinate to the Wonderland Constitution, Wonderland Operating Standard, Domain Standards, and Policies, and governing downstream Technical Specifications, Operational Runbooks, Evidence Records, and Implementation Guides.

## 2. Normative Decision

- **MUST Treat as Immutable Golden Starting Point:** `/Users/Wonderland/wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img` MUST serve as the canonical immutable golden starting point for Debian workloads unless a different Debian build or alternative Linux distribution is explicitly specified.
- **MUST Keep Source Read-Only:** Consumers MUST NOT modify or mount `/Users/Wonderland/wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img` writable in place. Any mutable boot, container, or harness run MUST branch from a disposable copy (such as an APFS Copy-on-Write clone via `cp -c`) or isolated staging overlay.
- **MUST Verify Digest Prior to Branching:** Consumers MUST verify `golden-debian-trixie-0.1.0.img.sha256` before using the image as a source baseline.
- **MUST Separate Byte Integrity from Runtime Proof:** Matching SHA-256 digests and manifests MUST be recorded as artifact integrity proof, distinct from end-to-end `vfkit` boot, guest execution exit status, and zero-residue teardown verification.

## 3. Epistemic Status and Evidence

- **KNOWN:** `golden-debian-trixie-0.1.0.img` (`4fe3b56eb5df40f8f433217d3f2491193aa1d4d954c542edbea2b231e67b0e58`), `golden-debian-trixie-0.1.0.tar` (`95c31f7fee304ec87eb003a3524e662c2012f70b48ee12c68018dd4068d09348`), `golden-debian-trixie-0.1.0.manifest.json`, `golden-debian-trixie-0.1.0-custom-files.manifest.json`, and the embedded guest files (`/etc/wonderland/custom.conf` and `/usr/local/bin/wonderland-healthcheck`) match their expected SHA-256 digests.
- **KNOWN:** `tests/test_zero_residue.sh` passed (`PASS: Zero persistent process or staging residue detected.`) on harness runs, while supervisor runs against `/tmp/golden-debian-trixie-test.img` and `guest/rootfs.img` hit the `30s` `max_execution_secs` timeout (`exit code 124`).
- **INFERRED:** Branching via APFS Copy-on-Write (`cp -c`) preserves the golden image bytes while isolating test mutations.
- **PROPOSED:** Resolving the `30s` guest exit/poweroff behavior in `daemonless-machine/reference-harness` on a cloned test image to complete end-to-end runtime verification evidence.
- **UNKNOWN:** Whether the `30s` timeout on the test clone stemmed from guest init/agent behavior or kernel/initrd handoff without inspecting guest console output.

## 4. Consequences, Alternatives, and Recovery

- **Consequences:** All default Debian workflows gain a reproducible, auditable starting point without accidental drift of the golden image. Teams must explicitly declare overrides when testing alternative Linux builds or suites.
- **Alternatives Considered and Rejected:** Mutating `golden-debian-trixie-0.1.0.img` directly in place or rebuilding a fresh rootfs from scratch for every test run was rejected because direct mutation risks corrupting the baseline and ad-hoc rebuilds introduce avoidable drift and resource overhead.
- **Recovery / Rollback:** If a test clone or temporary staging artifact becomes corrupted, delete the temporary clone (such as `/tmp/golden-debian-trixie-test.img`) and re-verify `shasum -a 256 -c golden-debian-trixie-0.1.0.img.sha256` from `/Users/Wonderland/wonderland/images/debian-golden/out`.
