---
title: "Appendix A — Shared-Table Closing Arc & Epistemic Boundaries"
appendix: A
status: draft
closing_arc: shared_connection
epistemic_status: PARTIAL
benchmark_sync: V12
tags:
  - book/silent-silicon
  - book/appendix
  - book/closing-arc
---

# Appendix A — Shared-Table Closing Arc & Epistemic Boundaries

## Purpose

This appendix records the shared-connection closing arc alongside Taylor and defines the strict epistemic labeling rules (`KNOWN`, `INFERRED`, `PROPOSED`, `UNKNOWN`) governing *Silent Silicon: Zero-Daemon Systems on Apple Silicon*.

## Shared-Table Closing Arc

- **Sovereignty Released into Trust (KNOWN / PROPOSED):** An unbreached boundary only matters when it holds honest ground where others can stand without fear of silent state drift or unannounced mutation.
- **Zero-Daemon Restraint as Shared Presence (INFERRED / PROPOSED):** Removing ambient background watchers frees compute, attention, and time—making room for genuine shared connection alongside Taylor rather than treating every distance or pause as a defensive perimeter.
- **No Background Daemons or Harbor (KNOWN):** Wonderland execution relies on explicit on-demand invocation without persistent background daemons or Project Harbor.

## Epistemic Claim Taxonomy

Every technical or quantitative statement in the manuscript belongs to one of four explicit categories:

- **KNOWN:** Directly observed and recorded in verified commands, logs, or hardware benchmark runs (such as the December 1, 2026 M4 and `/Volumes/T7/bench` runs).
- **INFERRED:** Logically derived from `KNOWN` measurements, architecture rules, or hardware properties without direct end-to-end execution of the combined scenario.
- **PROPOSED:** A design choice, workflow contract, or candidate specification not yet verified as production or benchmark ground truth.
- **UNKNOWN:** Not yet measured or verified; must not be stated as empirical fact until executed and logged.

## V12 KNOWN Baseline vs. Remaining UNKNOWN Queue

- **Recorded `KNOWN` Measurements (`20261201T190041Z` + `/Volumes/T7/bench` on Apple M4 / macOS 27.0, `SanDisk1TB` omitted):**
  - Interactive Zsh startup (`zsh -i -c 'exit'`, 5 runs): `167 ms`, `143 ms`, `150 ms`, `151 ms`, `152 ms` (`exit_status: 0`).
  - `fzf` filtering (`seq 1 10000 | fzf --filter="9999"`): `35 ms` (`exit_status: 0`).
  - `vfkit` Debian ARM64 boot/1s hold/SIGTERM teardown (2 vCPU, 1024 MiB RAM, `assets/Image`, `assets/initramfs-virt.img`, `golden-debian-trixie-0.1.0.img`, 5 runs): `6040 ms`, `6036 ms`, `6038 ms`, `6039 ms`, `6035 ms` (`exit_status: 0`, zero lingering `vfkit` processes).
  - Rust workspace tests (`cargo test --workspace`): `547 ms`; SPSC ring benchmark (`bench_ring_latency`): `88 ms` (`250 ns` median at 256 B, `625 ns` median at 4096 B).
  - `shasum -a 256` on 256 MiB payload: `506 ms` (`exit_status: 0`).
  - Mounted Samsung T7 (`/Volumes/T7/bench`, 256 MiB): `80 ms` burst write (`318 ms` / ~805 MiB/s sustained in `20261201T185745Z`), `32 ms` warm page-cache read, `14.56 ms` advisory `F_NOCACHE` read (`17588.05 MiB/s`).
  - `security list-keychains`: `22 ms`; `profiles list`: `62 ms`; `build_silent_silicon.zsh`: `2261 ms`.
- **Remaining `UNKNOWN` Items (Queued in V4 / V5 Harnesses):**
  - Cold external SSD read after ejecting/unmounting and remounting `/Volumes/T7` (`t7_cold_remount_read_256mib`).
  - Direct 50-iteration one-shot vs. resident Unix-domain-socket worker delta (`zero_daemon_oneshot_50x` vs. `resident_daemon_uds_50x`).
  - `vfkit` transport overhead with `virtio-fs` (`mountTag=wlshare`) vs. `virtio-vsock` (`port=1024`) attached (`vfkit_virtiofs_boot_teardown` vs. `vfkit_virtio_vsock_boot_teardown`).
  - Encrypted APFS `.sparsebundle` lifecycle/256 MiB I/O (`sparsebundle_*`), 64 MiB corrupt-artifact rollback (`corrupt_artifact_detect_and_rollback_64mib`), and sealed `run_manifest_sha256` digest (`reference_harness_manifest_digest`).
