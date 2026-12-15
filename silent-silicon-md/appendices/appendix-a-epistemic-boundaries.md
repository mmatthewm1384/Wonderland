---
title: "Appendix A — Shared-Table Closing Arc & Epistemic Boundaries"
appendix: A
status: v3-compiled
closing_arc: shared_connection
epistemic_status: PARTIAL
benchmark_sync: V12+20261214T222722Z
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

- **KNOWN:** Directly observed and recorded in verified commands, logs, or hardware benchmark runs (such as the December 1 and December 5, 2026 M4 collector runs).
- **INFERRED:** Logically derived from `KNOWN` measurements, architecture rules, or hardware properties without direct end-to-end execution of the combined scenario.
- **PROPOSED:** A design choice, workflow contract, or candidate specification not yet verified as production or benchmark ground truth.
- **UNKNOWN:** Not yet measured or verified; must not be stated as empirical fact until executed and logged.

## Verified KNOWN Baseline vs. Remaining UNKNOWN Queue

- **Recorded `KNOWN` Measurements (`20261201T190041Z` + `/Volumes/T7/bench` on Apple M4 / macOS 27.0, `SanDisk1TB` omitted):**
  - Interactive Zsh startup (`zsh -i -c 'exit'`, 5 runs): `167 ms`, `143 ms`, `150 ms`, `151 ms`, `152 ms` (`exit_status: 0`).
  - `fzf` filtering (`seq 1 10000 | fzf --filter="9999"`): `35 ms` (`exit_status: 0`).
  - `vfkit` Debian ARM64 boot/1s hold/SIGTERM teardown (2 vCPU, 1024 MiB RAM, `assets/Image`, `assets/initramfs-virt.img`, `golden-debian-trixie-0.1.0.img`, 5 runs): `6040 ms`, `6036 ms`, `6038 ms`, `6039 ms`, `6035 ms` (`exit_status: 0`, zero lingering `vfkit` processes).
  - Rust workspace tests (`cargo test --workspace`): `547 ms`; SPSC ring benchmark (`bench_ring_latency`): `88 ms` (`250 ns` median at 256 B, `625 ns` median at 4096 B).
  - `shasum -a 256` on 256 MiB payload: `506 ms` (`exit_status: 0`).
  - Mounted Samsung T7 (`/Volumes/T7/bench`, 256 MiB): `80 ms` burst write (`318 ms` / ~`805 MiB/s` sustained in `20261201T185745Z`), `32 ms` warm page-cache read, `14.56 ms` advisory `F_NOCACHE` read (`17588.05 MiB/s`).
  - `security list-keychains`: `22 ms`; `profiles list`: `62 ms`; `build_silent_silicon.zsh`: `2261 ms`.
- **Promoted V4, V5 & Cold-Remount `KNOWN` Measurements (`20261201T231232Z` & `20261201T231403Z`):**
  - 50x one-shot vs. transient UDS worker (`20261201T231403Z`): `zero_daemon_oneshot_50x` `146 ms` vs. `resident_daemon_uds_50x` `42 ms`, `bench_ring_latency_verify` `230 ms` (`exit_status: 0`).
  - `vfkit` transport attachments (`20261201T231403Z`): `vfkit_virtiofs_boot_teardown` `6051 ms` vs. `vfkit_virtio_vsock_boot_teardown` `6040 ms` (`exit_status: 0`).
  - 1 GiB AES-256 `.sparsebundle` & rollback (`20261201T231232Z`): `sparsebundle_create_1g_aes256` `1067 ms`, `sparsebundle_attach_mount` `332 ms`, `sparsebundle_write_256mib_fsync` `471 ms`, `sparsebundle_read_256mib` `34 ms`, `sparsebundle_detach` `701 ms`, `corrupt_artifact_detect_and_rollback_64mib` `351 ms` (`exit_status: 0`).
  - Cold external remount read: `t7_vault_hot_cold_remount_read_256mib` on `/Volumes/T7_VAULT_HOT` (`/dev/disk5s2`) `6893 ms` (`exit_status: 0`).
- **December 5 M4 Collector `KNOWN` Measurements (`20261205T000505Z`–`20261205T153535Z`):**
  - `zsh_interactive_startup_10x`: `mean 206.802 ms`, `median 202.371 ms`; `sha256_corpus_500x`: `31.523 ms` (`146,460` B, `2215.47 MiB/s`); `termios_raw_restore`: `29–33 ms`; `keychain_list_read_only`: `32–34 ms`; `virtio_vsock_runtime_probe`: `395–909 ms` (`vsock_socket_matches: 1`).
  - `merkle_dag_corpus_lineage` (`20261205T153535Z`): `26` files (`357,362` B) built in `5.597 ms` and verified in `0.003 ms` (`60.89 MiB/s`, `sha256_stdlib`).
  - `spsc_arm64_tail_scaling` (`20261205T153034Z` / `20261205T153535Z`): `64 B` (`p50 0.042 µs`, `p99 0.084 µs`, `p99.9 0.125 µs`), `512 B` (`p50 0.125 µs`, `p99 0.167 µs`, `p99.9 0.167–0.209 µs`), `4096 B` (`p50 0.084–0.167 µs`, `p99 0.708–1.083 µs`, `p99.9 0.917–1.500 µs`), `65536 B` (`p50 3.291–4.209 µs`, `p99 8.333–14.167 µs`, `p99.9 17.250–60.458 µs`).
- **December 14, 2026 M4 Snapshot & Ledger Runs (`20261214T160511Z`, `20261214T222343Z`, `20261214T222722Z`):**
  - `build_silent_silicon.zsh` (`20261214T160511Z`): `2739.526 ms` (run 1) and `2525.725 ms` (run 2); `cargo_test_workspace`: `1926.632 ms`; `release_and_export_shasum_verify`: `64.459–68.464 ms` (`rc=0`); `release_artifacts_sha256_hash` (10 runs): `37.427–47.912 ms` (`rc=0`).
  - `20261214T160511Z` non-zero/skipped probes (`KNOWN` observations): `spark_vsock_agent_uds_probe` exited `1` (`60.797 ms` on `vsock-agent.sock`), and `vfkit_debian_slim_ephemeral_cycle` exited `2` (`skipped=missing_vfkit_or_guest_assets`).
  - `20261214T222343Z` / `20261214T222722Z` & `v1.0.0` bundle (`80` pages, `0.1802` in spine, `spine_text_eligible: true`, `12.4302 x 9.2500` in full cover with `0.125` in bleed, `3729 x 2775` px at 300 DPI, EPUB `e89519927eaebbece1ddcd391a26ddd020c310cdc080fb9bd07322d657f08d4f`, PDF `006c7b077bfda122d91181440930b80d69114c89e20651ec99d056244dd2b996`, ZIP `sha256: 252134980152231df309a470e10e12f53950fa9632fc9d38da88ae20128435d7`, `run_manifest_sha256: 0acebb1d153e1f256af8ebb4d35e8c2537055959c15b721f757b0d1935be0f5b` sealed in `1.500 ms`) are recorded in `claims-and-evidence.md`.
  - `cargo test --workspace` (`2026-12-14`): `7` passed (`cas_store`: `3`, `crystal_ledger`: `2`, `prism_core`: `2`; `wonderland_spark`: `0` unit tests; `0` doc-tests) in `1.175s` total (`0.25s` user, `0.29s` sys, `45%` CPU).
  - `Mac16,12` `powermetrics` active sampling (`2026-12-14 18:20:05–18:20:09 -0800`, OS `26B131`): combined power `8696–8803 mW` across four ~`1s` intervals (`CPU 8666–8773 mW`, `GPU 19–36 mW`, `ANE 0 mW`, P-Cluster active residency `99.98–100.00%`).
  - `flow_free_purge.cpython-315.pyc --dry-run` (`2026-12-14`, `/tmp` 1-file fixture): `0.043s` total (`0.02s` user, `0.01s` sys, `67%` CPU), `files_scanned: 1`, `files_purged: 0`, `tokens_reclaimed: 6`, `redactions_applied: 3`, `status: "PASS"`.
- **Remaining `UNKNOWN` Queue:**
  - `virtio_vsock_active_rtt` (`UNKNOWN` in `20261205T153535Z`: `vsock_socket_not_bound_or_guest_listener_inactive`).
  - Idle/active Apple M4 power draw distributions, native BLAKE3 full-corpus hashing, guest-internal init readiness prior to `SIGTERM`, sealed `run_manifest_sha256` digest timing, peer sync reconciliation latency, `.mobileconfig` install latency, and `flow_free_purge.py` / `Ctrl+X f` widget cycle latency.
  - Tailscale ping to `iphone171` (`100.88.17.32`, `2026-12-14 18:43` PST): `14ms` direct pong (`via 10.144.66.27:41641`) with `syncthing` (`16603`, `16442`) and `tailscaled` (`551`) active; end-to-end file sync reconciliation remains `UNKNOWN`.
  - `vsock-agent.sock` probe (`2026-12-14 18:42` PST): socket absent in `sparks/debian-trixie-core/run/`, printing `vsock-agent.sock not present; virtio_vsock_active_rtt=UNKNOWN`.
  - `flow_free_purge.cpython-315.pyc --dry-run` (`2026-12-14 18:43` PST, `/tmp` 1-file fixture): `0.043s` total (`0.02s` user, `0.01s` sys, `67%` CPU), `files_scanned: 1`, `files_purged: 0`, `tokens_reclaimed: 6`, `redactions_applied: 3`, `status: "PASS"`; `/Users/Wonderland/wonderland/crystals/aether_traps` absent.
  - `Mac16,12` `powermetrics` quiescent/idle sampling (`2026-12-14 19:23:11–19:23:15 -0800`, OS `26B131`): combined power `80–136 mW` across five ~`1s` intervals (`CPU 60–115 mW`, `GPU 18–22 mW`, `ANE 0 mW`, P-Cluster active residency `0.00%`, E-Cluster active residency `0.00–4.15%`).
  - `Mac16,12` `powermetrics` active sampling (`2026-12-14 18:51:13–18:51:17 -0800`, OS `26B131`): combined power `8719–8818 mW` across five ~`1s` intervals (`CPU 8685–8778 mW`, `GPU 31–40 mW`, `ANE 0 mW`, P-Cluster active residency `100.00%`).
