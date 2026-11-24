---
Title: Immutable Golden Debian Trixie Baseline Operations
Stable ID: RUN-DEBIAN-001
Status: Active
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

* **Concepts:** runbook, debian, trixie, golden, baseline, build, rootfs, vfkit, vm, micro-vm, image, recovery

## 1. Purpose, Scope, and Authority

- **Purpose:** Define how Wonderland consumes `golden-debian-trixie-0.1.0.img` as an immutable golden starting point for Debian workloads.
- **Scope:** Applies to `wonderland/golden-debian:0.1.0` (`trixie`, `linux/arm64`) under `/Users/Wonderland/wonderland/images/debian-golden/out/` and ephemeral APFS CoW clones or harness runs branching from it. Alternative Linux builds or custom suites are out of scope unless explicitly requested.
- **Authority Tier:** Operational Runbook (governed by Wonderland Constitution, Operating Standard, Domain Standards, Policies, ADRs, and Technical Specifications).

## 2. Normative Requirements

- **MUST Verify Digest Before Branching:** Operators MUST verify `golden-debian-trixie-0.1.0.img.sha256` (`4fe3b56eb5df40f8f433217d3f2491193aa1d4d954c542edbea2b231e67b0e58`) before branching any test or runtime copy.
- **MUST NOT Mutate Golden Source:** Operators MUST NOT write directly to `/Users/Wonderland/wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img`; all mutable boot or container tests MUST use a Copy-on-Write clone (`cp -c`) or isolated staging artifact.
- **SHOULD Separate Byte Integrity from Runtime Proof:** Operators SHOULD record SHA-256 verification and runtime execution/teardown outcomes separately.

## 3. Epistemic Status & Evidence

- **KNOWN:** `golden-debian-trixie-0.1.0.img` (`4fe3b56eb5df40f8f433217d3f2491193aa1d4d954c542edbea2b231e67b0e58`), `golden-debian-trixie-0.1.0.tar`, both manifests, and embedded files `/etc/wonderland/custom.conf` and `/usr/local/bin/wonderland-healthcheck` match their recorded SHA-256 digests.
- **INFERRED:** Cloning via `cp -c` on APFS preserves the golden baseline while isolating test writes.
- **PROPOSED:** Using a dedicated CoW clone for end-to-end `vfkit` and `reference-harness` exit-status verification.
- **UNKNOWN:** Unmodified runtime completion before `max_execution_secs` without timeout (`exit code 124`) on the test clone.

## 4. Non-Normative Rationale, Examples, and Recovery

- **Rationale:** Keeping one verified base image as a read-only starting point prevents configuration drift across experiments and micro-VM runs.
- **Example Clone Command:** `cp -c /Users/Wonderland/wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img /tmp/golden-debian-trixie-test.img`
- **Recovery / Rollback:** Remove temporary test clones (such as `/tmp/golden-debian-trixie-test.img`) and re-verify `shasum -a 256 -c golden-debian-trixie-0.1.0.img.sha256` from `/Users/Wonderland/wonderland/images/debian-golden/out`.
