# Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)

## Summary

Master epistemic ledger tracking what is established (KNOWN), logically derived (INFERRED), proposed in architecture or prose (PROPOSED), or not yet measured/verified (UNKNOWN) across the Silent Silicon manuscript.

## Ledger Entries

| Claim / Area | Status | Notes & Scope |
| :---- | :---- | :---- |
| Primary target workstation is an Apple M4 MacBook Air running macOS 27.0 with Zsh, Rust, Python, and Swift toolchains | KNOWN | Established workstation configuration |
| Zero-daemon execution model omits persistent background daemons in favor of explicit on-demand invocation | KNOWN | Adopted architectural rule |
| Guest micro-VMs standardize on vfkit ARM64 with slim Debian images (debian:trixie-slim / debian:bookworm-slim) | KNOWN | Adopted guest runtime standard |
| SPSC shared-memory rings require ARM64 Acquire/Release synchronization and disjoint single-producer/single-consumer ownership | KNOWN | Core concurrency invariant for ARM64 relaxed memory ordering |
| Durable lineage uses SHA-256 and BLAKE3 Merkle-DAG structures; ephemeral items prompt with a 1440-minute default TTL; sovereign vaults use APFS .sparsebundle, volatile scratch/RAM, and 1TB external SSDs | KNOWN | Adopted storage and lifecycle rules |
| 50x one-shot invocation (zero\_daemon\_oneshot\_50x: 146 ms) vs. 50x UDS baseline (resident\_daemon\_uds\_50x: 42 ms) and bench\_ring\_latency\_verify (230 ms) measured on workstation | KNOWN | silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl (exit\_status: 0\) |
| vfkit boot/teardown timing with virtiofs (vfkit\_virtiofs\_boot\_teardown: 6051 ms) and virtio-vsock (vfkit\_virtio\_vsock\_boot\_teardown: 6040 ms) measured on workstation | KNOWN | silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl (exit\_status: 0\) |
| 1 GiB AES-256 .sparsebundle lifecycle (create 1067 ms, attach/mount 332 ms, 256 MiB write+fsync 471 ms, 256 MiB read 34 ms, detach 701 ms) and 64 MiB corrupt-artifact detect/rollback (351 ms) measured on workstation | KNOWN | silent-silicon-build/benchmarks/20261201T231232Z/results.jsonl (exit\_status: 0\) |
| Cold remount sequential read of 256 MiB on /Volumes/T7\_VAULT\_HOT (/dev/disk5s2) completes in 6893 ms (t7\_vault\_hot\_cold\_remount\_read\_256mib) | KNOWN | Measured exit\_status: 0, elapsed\_ms: 6893 on 2026-12-01; probe files cleaned up |
| Explicit, on-demand invocation reduces idle background state drift and simplifies post-run cleanup compared to long-lived daemons | INFERRED | Follows directly from removing resident background state and scoping process lifetime to explicit invocations |
| Specific manuscript chapter prose, structure, and layered verification patterns across Chapters 01-09 | PROPOSED | Drafted manuscript structure awaiting revision passes and empirical run verification |
| Idle and active M4 power draw distributions; SPSC p99/p99.9 tail latency across varied payload sizes, ring layouts, and execution boundaries; full-corpus BLAKE3 throughput and Merkle-DAG lineage verification timing; guest-internal init readiness prior to SIGTERM (Ch. 02); sealed run\_manifest\_sha256 end-to-end digest timing (Ch. 03); multi-component rollback recovery and full verification suite runtime (Ch. 05); active virtio-vsock/virtio-fs payload round-trips (Ch. 06); Tailscale/Syncthing peer reconciliation latency (Ch. 07); interactive .mobileconfig install/unlock latency (Ch. 08); and flow\_free\_purge.py / Ctrl+X f widget cycle latency (Ch. 09\) | UNKNOWN | Remaining genuinely unmeasured items across hardware, SPSC, Merkle-DAG, and chapter workflows |

### Promoted V4, V5 & T7\_VAULT\_HOT Cold Read Results (2026-12-01, KNOWN)

| Claim / Measurement | Status | Notes & Scope |
| :---- | :---- | :---- |
| 50x one-shot invocation (zero\_daemon\_oneshot\_50x: 146 ms) vs. 50x UDS baseline (resident\_daemon\_uds\_50x: 42 ms) and bench\_ring\_latency\_verify (230 ms) | KNOWN | silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl (exit\_status: 0\) |
| vfkit boot/teardown timing with virtiofs (vfkit\_virtiofs\_boot\_teardown: 6051 ms) and virtio-vsock (vfkit\_virtio\_vsock\_boot\_teardown: 6040 ms) | KNOWN | silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl (exit\_status: 0\) |
| 1 GiB AES-256 .sparsebundle lifecycle (create 1067 ms, attach/mount 332 ms, 256 MiB write+fsync 471 ms, 256 MiB read 34 ms, detach 701 ms) and 64 MiB corrupt-artifact detect/rollback (351 ms) | KNOWN | silent-silicon-build/benchmarks/20261201T231232Z/results.jsonl (exit\_status: 0\) |
| Cold remount sequential read of 256 MiB on /Volumes/T7\_VAULT\_HOT (/dev/disk5s2) completes in 6893 ms (t7\_vault\_hot\_cold\_remount\_read\_256mib) | KNOWN | Measured exit\_status: 0, elapsed\_ms: 6893 on 2026-12-01; probe files cleaned up |

## Measured M4 Local Probe Ledger

* Source Collector: silent-silicon-build/benchmarks/20261205T000505Z/results.jsonl  
* Newly Measured Metrics (KNOWN):  
  * zsh\_interactive\_startup\_10x (20261205T000505Z, KNOWN): exit\_status: 0, mean\_ms: 206.802, median\_ms: 202.371  
  * sha256\_corpus\_500x (20261205T000505Z, KNOWN): exit\_status: 0, elapsed\_ms: 31.523, corpus\_bytes: 146460, passes: 500, mib\_per\_sec: 2215.47  
  * spsc\_ring\_50k\_microbench (20261205T000505Z, KNOWN): exit\_status: 0, elapsed\_ms: 17.314, iterations: 50000, p50\_us: 0.25, p99\_us: 0.292, p999\_us: 1.334  
* Unmeasured / Gated Metrics (UNKNOWN):  
  * termios\_raw\_restore (29-33 ms) and keychain\_list\_read\_only (32-34 ms) were subsequently measured as KNOWN in the 2026-12-05 collector runs (20261205T031753Z through 20261205T050511Z).  
  * Idle/active M4 power draw distributions, guest-internal init readiness prior to SIGTERM, active virtio-vsock/virtio-fs payload round-trips, full-corpus BLAKE3/Merkle-DAG verification, and remaining chapter-specific metrics remain UNKNOWN until executed.

## Linked Chapters

* \[\[01-zero-daemon-premise\|01 — The The Zero-Daemon Premise\]\]  
* \[\[02-vfkit-arm64-microvms\|02 — vfkit & Ephemeral ARM64 Micro-VMs\]\]  
* \[\[03-spsc-arm64-barriers\|03 — SPSC Rings & ARM64 Acquire/Release Barriers\]\]  
* \[\[04-merkle-dag-and-ttls\|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults\]\]  
* \[\[05-verification-and-recovery\|05 — Reproducible Verification & Clean Rollback\]\]  
* \[\[06-guest-host-transports-ffi-tty\|06 — Guest-Host Transports, FFI & Raw TTY Sessions\]\]  
* \[\[07-zero-trust-federation-sync\|07 — Zero-Trust Federation & Offline-First Sync Boundaries\]\]  
* \[\[08-secret-hygiene-keychain-profiles\|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles\]\]  
* \[\[09-terminal-ergonomics-cleanup-harnesses\|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses\]\]

---

title: "Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)" epistemic\_status: KNOWN source\_type: reference tags:

- book/silent-silicon  
- book/research

---

# Evidence Ledger (KNOWN / INFERRED / PROPOSED / UNKNOWN)

## Summary

Master epistemic ledger tracking what is established (`KNOWN`), logically derived (`INFERRED`), proposed in architecture or prose (`PROPOSED`), or not yet measured/verified (`UNKNOWN`) across the *Silent Silicon* manuscript.

## Ledger Entries

| Claim / Area | Status | Notes & Scope |
| :---- | :---- | :---- |
| Primary target workstation is an Apple M4 MacBook Air running macOS 27.0 with Zsh, Rust, Python, and Swift toolchains | KNOWN | Established workstation configuration |
| Zero-daemon execution model omits persistent background daemons in favor of explicit on-demand invocation | KNOWN | Adopted architectural rule |
| Guest micro-VMs standardize on vfkit ARM64 with slim Debian images (`debian:trixie-slim` / `debian:bookworm-slim`) | KNOWN | Adopted guest runtime standard |
| SPSC shared-memory rings require ARM64 Acquire/Release synchronization and disjoint single-producer/single-consumer ownership | KNOWN | Core concurrency invariant for ARM64 relaxed memory ordering |
| Durable lineage uses SHA-256 and BLAKE3 Merkle-DAG structures; ephemeral items prompt with a 1440-minute default TTL; sovereign vaults use APFS `.sparsebundle`, volatile scratch/RAM, and 1TB external SSDs | KNOWN | Adopted storage and lifecycle rules |
| 50x one-shot invocation (`zero_daemon_oneshot_50x`: `146 ms`) vs. 50x UDS baseline (`resident_daemon_uds_50x`: `42 ms`) and `bench_ring_latency_verify` (`230 ms`) measured on workstation | KNOWN | `silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl` (`exit_status: 0`) |
| `vfkit` boot/teardown timing with `virtiofs` (`vfkit_virtiofs_boot_teardown`: `6051 ms`) and `virtio-vsock` (`vfkit_virtio_vsock_boot_teardown`: `6040 ms`) measured on workstation | KNOWN | `silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl` (`exit_status: 0`) |
| 1 GiB AES-256 `.sparsebundle` lifecycle (create `1067 ms`, attach/mount `332 ms`, 256 MiB write+fsync `471 ms`, 256 MiB read `34 ms`, detach `701 ms`) and 64 MiB corrupt-artifact detect/rollback (`351 ms`) measured on workstation | KNOWN | `silent-silicon-build/benchmarks/20261201T231232Z/results.jsonl` (`exit_status: 0`) |
| Cold remount sequential read of 256 MiB on `/Volumes/T7_VAULT_HOT` (`/dev/disk5s2`) completes in `6893 ms` (`t7_vault_hot_cold_remount_read_256mib`) | KNOWN | Measured `exit_status: 0`, `elapsed_ms: 6893` on `2026-12-01`; probe files cleaned up |
| Explicit, on-demand invocation reduces idle background state drift and simplifies post-run cleanup compared to long-lived daemons | INFERRED | Follows directly from removing resident background state and scoping process lifetime to explicit invocations |
| Specific manuscript chapter prose, structure, and layered verification patterns across Chapters 01–09 | PROPOSED | Drafted manuscript structure awaiting revision passes and empirical run verification |
| Idle/active M4 power draw distributions, SPSC p99/p99.9 tail latency across ring sizes, and full-corpus SHA-256/BLAKE3 throughput figures | UNKNOWN | Remaining metrics not yet logged in the `2026-12-01` benchmark runs |

### Promoted V4, V5 & T7\_VAULT\_HOT Cold Read Results (2026-12-01, KNOWN)

| Claim / Measurement | Status | Notes & Scope |
| :---- | :---- | :---- |
| 50x one-shot invocation (`zero_daemon_oneshot_50x`: `146 ms`) vs. 50x UDS baseline (`resident_daemon_uds_50x`: `42 ms`) and `bench_ring_latency_verify` (`230 ms`) | KNOWN | `silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl` (`exit_status: 0`) |
| `vfkit` boot/teardown timing with `virtiofs` (`vfkit_virtiofs_boot_teardown`: `6051 ms`) and `virtio-vsock` (`vfkit_virtio_vsock_boot_teardown`: `6040 ms`) | KNOWN | `silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl` (`exit_status: 0`) |
| 1 GiB AES-256 `.sparsebundle` lifecycle (create `1067 ms`, attach/mount `332 ms`, 256 MiB write+fsync `471 ms`, 256 MiB read `34 ms`, detach `701 ms`) and 64 MiB corrupt-artifact detect/rollback (`351 ms`) | KNOWN | `silent-silicon-build/benchmarks/20261201T231232Z/results.jsonl` (`exit_status: 0`) |
| Cold remount sequential read of 256 MiB on `/Volumes/T7_VAULT_HOT` (`/dev/disk5s2`) completes in `6893 ms` (`t7_vault_hot_cold_remount_read_256mib`) | KNOWN | Measured `exit_status: 0`, `elapsed_ms: 6893` on `2026-12-01`; probe files cleaned up |

## Measured M4 Local Probe Ledger

- **Source Collector:** `silent-silicon-build/benchmarks/20261205T000505Z/results.jsonl`  
- **Newly Measured Metrics (`KNOWN`):**  
  - `zsh_interactive_startup_10x` (`20261205T000505Z`, `KNOWN`): exit\_status: 0, mean\_ms: 206.802, median\_ms: 202.371  
  - `sha256_corpus_500x` (`20261205T000505Z`, `KNOWN`): exit\_status: 0, elapsed\_ms: 31.523, corpus\_bytes: 146460, passes: 500, mib\_per\_sec: 2215.47  
  - `spsc_ring_50k_microbench` (`20261205T000505Z`, `KNOWN`): exit\_status: 0, elapsed\_ms: 17.314, iterations: 50000, p50\_us: 0.25, p99\_us: 0.292, p999\_us: 1.334  
- **Unmeasured / Gated Metrics (`UNKNOWN`):**  
  - `vfkit_virtio_vsock_termios_keychain_power` (`UNKNOWN`, `skipped_missing_fixture`): remains unmeasured until dedicated harness execution.

## Linked Chapters

- \[\[01-zero-daemon-premise\|01 — The Zero-Daemon Premise\]\]  
- \[\[02-vfkit-arm64-microvms\|02 — vfkit & Ephemeral ARM64 Micro-VMs\]\]  
- \[\[03-spsc-arm64-barriers\|03 — SPSC Rings & ARM64 Acquire/Release Barriers\]\]  
- \[\[04-merkle-dag-and-ttls\|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults\]\]  
- \[\[05-verification-and-recovery\|05 — Reproducible Verification & Clean Rollback\]\]  
- \[\[06-guest-host-transports-ffi-tty\|06 — Guest-Host Transports, FFI & Raw TTY Sessions\]\]  
- \[\[07-zero-trust-federation-sync\|07 — Zero-Trust Federation & Offline-First Sync Boundaries\]\]  
- \[\[08-secret-hygiene-keychain-profiles\|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles\]\]  
- \[\[09-terminal-ergonomics-cleanup-harnesses\|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses\]\]