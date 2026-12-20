---
title: "Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)"
status: v3-compiled
epistemic_status: PARTIAL
benchmark_sync: V12+20261214T222722Z
source_type: reference
tags:
- book/silent-silicon
- book/research
- book/evidence-ledger
---

# Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)

## Summary

Master epistemic ledger tracking what is established (`KNOWN`), logically derived (`INFERRED`), proposed in architecture or prose (`PROPOSED`), or not yet measured/verified (`UNKNOWN`) across *Silent Silicon: Zero-Daemon Systems on Apple Silicon* (Chapters 01–10 and Appendices A–C).

## Ledger Entries

| Claim / Area | Status | Notes & Scope |
| :---- | :---- | :---- |
| Primary target workstation is an Apple M4 MacBook Air running macOS 27.0 with Zsh, Rust, Python, and Swift toolchains | `KNOWN` | Established workstation configuration |
| Zero-daemon execution model omits persistent background daemons in favor of explicit on-demand invocation without Project Harbor | `KNOWN` | Adopted architectural rule across Chapters 01–10 and Appendix A |
| Shared-connection closing arc alongside Taylor (`10-shared-table-zero-daemon-restraint.md`, `1,970` words) | `KNOWN` | Reconciled in Chapter 10 and Appendix A; replaces solitary fortress framing with shared-table restraint |
| Guest micro-VMs standardize on `vfkit` ARM64 with slim Debian images (`debian:trixie-slim` / `debian:bookworm-slim`) | `KNOWN` | Adopted guest runtime standard |
| SPSC shared-memory rings require ARM64 Acquire/Release synchronization and disjoint single-producer/single-consumer ownership | `KNOWN` | Core concurrency invariant for ARM64 relaxed memory ordering |
| Durable lineage uses SHA-256 and BLAKE3 Merkle-DAG structures; ephemeral items prompt with a 1440-minute default TTL; sovereign vaults use APFS `.sparsebundle`, volatile scratch/RAM, and 1TB external SSDs | `KNOWN` | Adopted storage and lifecycle rules |
| V12 baseline (`2026-12-01` `20261201T190041Z` / `20261201T185745Z`): interactive Zsh startup `143–167 ms`, `fzf` 10k filter `35 ms`, `vfkit` 5-run boot/1s hold/SIGTERM teardown `6035–6040 ms` (zero lingering processes), `cargo test --workspace` `547 ms`, `bench_ring_latency` `88 ms` (`250 ns` at 256 B, `625 ns` at 4096 B), `shasum -a 256` 256 MiB `506 ms`, Samsung T7 256 MiB `80 ms` burst / `318 ms` (~`805 MiB/s`) sustained write, `32 ms` warm read, `14.56 ms` `F_NOCACHE` read, `security list-keychains` `22 ms`, `profiles list` `62 ms`, `build_silent_silicon.zsh` `2261 ms` | `KNOWN` | Recorded on Apple M4 MacBook Air and `/Volumes/T7/bench` (`SanDisk1TB` omitted from that run) |
| 50x one-shot invocation (`zero_daemon_oneshot_50x`: `146 ms`) vs. 50x UDS baseline (`resident_daemon_uds_50x`: `42 ms`) and `bench_ring_latency_verify` (`230 ms`) | `KNOWN` | `silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl` (`exit_status: 0`) |
| `vfkit` boot/teardown timing with `virtiofs` (`vfkit_virtiofs_boot_teardown`: `6051 ms`) and `virtio-vsock` (`vfkit_virtio_vsock_boot_teardown`: `6040 ms`) | `KNOWN` | `silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl` (`exit_status: 0`) |
| 1 GiB AES-256 `.sparsebundle` lifecycle (create `1067 ms`, attach/mount `332 ms`, 256 MiB write+fsync `471 ms`, 256 MiB read `34 ms`, detach `701 ms`) and 64 MiB corrupt-artifact detect/rollback (`351 ms`) | `KNOWN` | `silent-silicon-build/benchmarks/20261201T231232Z/results.jsonl` (`exit_status: 0`) |
| Cold remount sequential read of 256 MiB on `/Volumes/T7_VAULT_HOT` (`/dev/disk5s2`) completes in `6893 ms` (`t7_vault_hot_cold_remount_read_256mib`) | `KNOWN` | Measured `exit_status: 0`, `elapsed_ms: 6893` on `2026-12-01`; probe files cleaned up |
| December 5 M4 probe suite (`20261205T000505Z` through `20261205T050511Z`): `zsh_interactive_startup_10x` (`mean 206.802 ms`, `median 202.371 ms`), `sha256_corpus_500x` (`31.523 ms` over `146,460` B / `2215.47 MiB/s`), `spsc_ring_50k_microbench` (`17.314 ms`, `p50 0.25 µs`, `p99 0.292 µs`, `p99.9 1.334 µs`), `termios_raw_restore` (`29–33 ms`), and `keychain_list_read_only` (`32–34 ms`) | `KNOWN` | `silent-silicon-build/benchmarks/20261205T000505Z/results.jsonl` and follow-up `2026-12-05` collectors (`exit_status: 0`) |
| `v1.0.0` release bundle (`releases/v1.0.0/silent-silicon-zero-daemon-v1.0.0.zip`, `2026-12-14`) | `KNOWN` | `80` pages (`6.0x9.0` in white paper, `0.1802` in spine, `spine_text_eligible: true`, `12.4302 x 9.2500` in full cover with `0.125` in bleed, `3729x2775` px at 300 DPI), EPUB `e89519927eaebbece1ddcd391a26ddd020c310cdc080fb9bd07322d657f08d4f`, PDF `006c7b077bfda122d91181440930b80d69114c89e20651ec99d056244dd2b996`, KDP spec `0d31117356572029fb0ca81d685bf4b79d943377505bdfa8683ffbde51a1d537`, ZIP `sha256: 252134980152231df309a470e10e12f53950fa9632fc9d38da88ae20128435d7`, EPUBCheck `0` errors/warnings, and verified `SHA256SUMS` across `exports/` and `releases/v1.0.0/` |
| December 14 M4 runs (`20261214T222343Z`, `20261214T222722Z` & `run_manifest_sha256`): `spsc_workspace_sweep` (`614 ms`), `manuscript_corpus_sha256` (`94 ms`; `11` top-level `.md` files / `51,847` B in `1.723 ms`), `vfkit_trixie_boot_sigterm` (`6046 ms` on `golden-debian-trixie-0.1.2.img`, `SIGTERM` captured at `14:23:45-08:00` with forced stop after timeout at `14:23:50-08:00`), `merkle_dag_corpus_lineage` (`145 ms`; `sha256_stdlib`, `32` files / `420,898` B, `build_ms: 5.74`, `verify_ms: 0.003`, `69.93 MiB/s`, tip `c0513d9bafa90b93f61f1dfa8bd5271bc3abba1199c23ab90f817663620d18a1`), `spsc_arm64_tail_scaling` (`878 ms`; `64 B` p50 `0.042 µs`/p99 `0.084 µs`/p999 `0.084 µs`, `512 B` p50 `0.125 µs`/p99 `0.167 µs`/p999 `0.250 µs`, `4096 B` p50 `0.166 µs`/p99 `0.750 µs`/p999 `1.041 µs`, `65536 B` p50 `4.333 µs`/p99 `13.125 µs`/p999 `45.875 µs`), and `run_manifest_sha256` seal (`1.500 ms`; `0acebb1d153e1f256af8ebb4d35e8c2537055959c15b721f757b0d1935be0f5b`) | `KNOWN` | Recorded on Apple M4 (`exit_status: 0`); `b3sum` not in `PATH` |
| Explicit, on-demand invocation reduces idle background state drift and simplifies post-run cleanup compared to long-lived daemons | `INFERRED` | Follows directly from removing resident background state and scoping process lifetime to explicit invocations |
| Back-panel subterranean corridor layout (`appendix-b-corridor-back-panel-notes.md`) and AURA token styling | `PROPOSED` | Specified in Appendix B; PNG artwork files (`silent-silicone-artwork.png`, cover PNGs) not yet staged in `silent-silicon-md/assets/` |
| Idle and active M4 power draw distributions (`powermetrics` unmeasured); full-corpus native BLAKE3 throughput (`b3sum` absent); guest-internal init readiness prior to `SIGTERM` (Ch. 02); multi-component rollback recovery and full verification suite runtime (Ch. 05); `virtio_vsock_active_rtt` (`vsock_socket_not_bound_or_guest_listener_inactive` in `20261214T222722Z`; `wl-vsock-agent` allowlists `nerdctl` commands rather than `PING_WL_PROBE`) and active `virtio-fs` payload round-trips (Ch. 06); Tailscale/Syncthing peer reconciliation latency (Ch. 07); interactive `.mobileconfig` install/unlock latency across `infra/ios-profiles/dist/*.mobileconfig` (Ch. 08); and `flow_free_purge.py` / `Ctrl+X f` widget cycle latency (`scripts/flow_free_purge.py` absent) (Ch. 09) | `UNKNOWN` | Genuinely unmeasured or unverified items retained as `UNKNOWN` for honest publication |

## Linked Chapters & Appendices

- [[01-zero-daemon-premise|01 — The Zero-Daemon Premise]]
- [[02-vfkit-arm64-microvms|02 — vfkit & Ephemeral ARM64 Micro-VMs]]
- [[03-spsc-arm64-barriers|03 — SPSC Rings & ARM64 Acquire/Release Barriers]]
- [[04-merkle-dag-and-ttls|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults]]
- [[05-verification-and-recovery|05 — Reproducible Verification & Clean Rollback]]
- [[06-guest-host-transports-ffi-tty|06 — Guest-Host Transports, FFI & Raw TTY Sessions]]
- [[07-zero-trust-federation-sync|07 — Zero-Trust Federation & Offline-First Sync Boundaries]]
- [[08-secret-hygiene-keychain-profiles|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles]]
- [[09-terminal-ergonomics-cleanup-harnesses|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses]]
- [[10-shared-table-zero-daemon-restraint|10 — The Shared Table & Zero-Daemon Restraint]]
- [[appendix-a-epistemic-boundaries|Appendix A — Shared-Table Closing Arc & Epistemic Boundaries]]
- [[appendix-b-corridor-back-panel-notes|Appendix B — Subterranean Server Corridor Back-Panel Notes]]
- [[appendix-c-build-epub-pdf-contract|Appendix C — On-Demand Build, EPUB & PDF Pipeline Contract]]

## Snapshot Cross-Check (`benchmarks/20261214T160511Z`)

- **Recorded (`KNOWN`):** `build_silent_silicon_zsh` (`2739.526 ms`, `2525.725 ms`), `cargo_test_workspace` (`1926.632 ms`), `release_and_export_shasum_verify` (3 runs, `64.459–68.464 ms`, `rc=0`), and `release_artifacts_sha256_hash` (10 runs, `37.427–47.912 ms`, `rc=0`).
- **Recorded Probe/Skip Outcomes (`KNOWN`):** `spark_vsock_agent_uds_probe` (`rc=1`, `60.797 ms`) and `vfkit_debian_slim_ephemeral_cycle` (`rc=2`, `skipped=missing_vfkit_or_guest_assets`) in `20261214T160511Z/results.jsonl`.
| Tailscale ping from `matthews-macbook-air` (`100.88.221.89`) to `iphone171` (`100.88.17.32`) returned a direct pong (`via 10.144.66.27:41641`) in `14ms` while `syncthing` (`PIDs 16603, 16442`) and `tailscaled` (`PID 551`) were running (`tailscale` CLI `1.106.5-t9427c4b5d` vs. daemon `1.104.5-t73a48057a` version notice); end-to-end Syncthing file sync reconciliation timing remains `UNKNOWN` | `KNOWN` | Observed via `tailscale status`, `tailscale ping --timeout 2s 100.88.17.32`, and `ps aux` on `2026-12-14` (`18:43` PST) |
| `wl_spark_probe_vsock_rtt "/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock"` reported `vsock-agent.sock not present; virtio_vsock_active_rtt=UNKNOWN` (`debian-trixie-core/run/` contained `gvproxy.pid`, `gvproxy.sock`, `vfkit-17ff9-5b2e.sock`, `vfkit-net.sock`, and `vfkit.pid`); active `virtio-vsock` round-trip latency remains `UNKNOWN` | `KNOWN` | Probed via `wl_spark_probe_vsock_rtt` on `2026-12-14` (`18:42` PST) |
| Active `virtio-vsock` round-trip probe (`virtio_vsock_active_rtt`) on `vfkit v0.6.4` with `golden-debian-trixie-0.1.4.img` still exposes no host-side `AF_UNIX` socket inode (`FileNotFoundError`, `errno: 2`, `sock_ready_elapsed_ms: 10728`, `vfkit_pid_alive: true`) despite `(listening)` log output and guest `AF_VSOCK` port `1024` bind | `UNKNOWN` | `silent-silicon-build/benchmarks/20261220T004137Z/results.jsonl`, `vfkit_transport.err`, and standalone PID `55328` `ls -la` check (`exit_status: 0`, `exports/SHA256SUMS` intact) |
| Repeat `virtio_vsock_active_rtt` probe on `vfkit v0.6.4` (`golden-debian-trixie-0.1.4.img`) confirmed `missing_host_unix_inode` (`errno: 2`, `sock_ready_elapsed_ms: 10778`, `vfkit_pid_alive: true`, `dag_tip: 051b99d2c303a2e22568391c64f084e984487e9cee351dfa84b89bbeb17f12cf`) with `(listening)` log output and a 5s `SIGTERM` forced-stop timeout (`timeout waiting for VM state, forcing stop`) | `UNKNOWN` | `silent-silicon-build/benchmarks/20261220T004843Z/results.jsonl` and `vfkit_transport.err` (`exit_status: 0`, `exports/SHA256SUMS` intact) |
| `flow_free_purge.cpython-315.pyc --dry-run` on `/tmp/flow-free-purge-bench.s0QCkW` (1-file fixture, `6` whitespace tokens, `3` redaction matches) completed in `0.043s` total (`0.02s` user, `0.01s` system, `67%` CPU) with `files_scanned: 1`, `files_purged: 0`, `tokens_reclaimed: 6`, `redactions_applied: 3`, and `status: "PASS"`; `/Users/Wonderland/wonderland/crystals/aether_traps` was absent and live purge/reconciliation remains `UNKNOWN` | `KNOWN` | Benchmarked via `time python3 .../flow_free_purge.cpython-315.pyc --dry-run --dir "$TMP_PURGE_DIR"` on `2026-12-14` (`18:43` PST, `exit_status: 0`) |
| `Mac16,12` (OS `26B131`) `powermetrics` quiescent/idle sampling (`2026-12-14 19:23:11–19:23:15 -0800`, five ~`1s` intervals, P-Cluster active residency `0.00%`, E-Cluster active residency `0.00–4.15%`, `ANE Power: 0 mW`) measured combined CPU+GPU+ANE power of `80–136 mW` (`CPU 60–115 mW`, `GPU 18–22 mW`), establishing an empirical idle baseline vs. `8696–9585 mW` active P-cluster runs | `KNOWN` | Sampled via `sudo powermetrics --samplers cpu_power,gpu_power -i 1000 -n 5` on `2026-12-14` (`19:23:11–19:23:15 -0800`) |
| Late 2026-12-15 benchmark runs (`20261215T212051Z`, `20261215T212312Z`, `20261215T215526Z`) recorded `KNOWN` host-side timings (`virtio_fs_host_fsync_rtt_ms`: `0.14 ms`, `keychain_mobileconfig_verify_ms`: `807.702 ms`, `native_blake3_throughput`: `2754.06 MB/s` over `1024.0 MB` in `371.815 ms`, `m4_powermetrics_sample_ms`: `432.193 ms`) while guest-dependent `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` remained `UNKNOWN` due to missing `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` and absent `/sbin/init` (`usr/sbin/init`) / `/usr/lib/systemd/systemd` in `rootfs-trixie-arm64.raw` | `KNOWN` / `UNKNOWN` | Recorded in `silent-silicon-md/benchmarks/20261215T21*/results.jsonl` on `2026-12-15` (`docs/silent-silicon-vfkit-benchmark-20261215` @ `d1de564a9`) |
