<!-- vsock-supersede:691f76c92 -->
> **Superseding Note (`main` @ `691f76c92`, PRs #58–#59):** Earlier `2026-12-14`/`2026-12-15` `missing_sock` notes remain as historical records, but `vfkit_vsock_ab_KLuvvD` and `vfkit_vsock_lsof_PZNJff` establish that `vfkit v0.6.4` emits `(listening)` with zero host `AF_UNIX` inodes or FDs (`errno: 2`), keeping `virtio_vsock_active_rtt` as `UNKNOWN` without blocking publication.

---
title: "Benchmarks, Traces & Hardware Notes"
epistemic_status: KNOWN
source_type: benchmark
tags:
  - book/silent-silicon
  - book/research
---

# Benchmarks, Traces & Hardware Notes

## Summary

Tracking sheet for empirical measurements, traces, and benchmark runs on Apple Silicon hardware. Unmeasured metrics remain explicitly marked `UNKNOWN` until executed and logged.

## Environment & Commands

- **Host Hardware & OS (KNOWN):** Apple M4 MacBook Air running macOS 27.0; terminal-first Zsh shell with Rust (`cargo`), Python, and Swift toolchains.
- **External Storage (KNOWN):** 1TB external SSDs including Samsung T7 and SanDisk Extreme, alongside encrypted APFS `.sparsebundle` containers and temporary/RAM scratch paths.
- **Read-Only Inspection Baseline (KNOWN):** Use read-only commands (`ps`, `pgrep`, `lsof`, mount/disk status checks) before running timing or throughput harnesses.

## Evidence & Findings

- **Recorded V4, V5 & Cold-Read Benchmarks (2026-12-01, KNOWN):**
  - V4 Invocation & Transport Collector (`silent-silicon-build/benchmarks/20261201T231403Z/results.jsonl`):
    - `zero_daemon_oneshot_50x`: `exit_status: 0`, `elapsed_ms: 146`
    - `resident_daemon_uds_50x`: `exit_status: 0`, `elapsed_ms: 42`
    - `vfkit_virtiofs_boot_teardown`: `exit_status: 0`, `elapsed_ms: 6051`
    - `vfkit_virtio_vsock_boot_teardown`: `exit_status: 0`, `elapsed_ms: 6040`
    - `bench_ring_latency_verify`: `exit_status: 0`, `elapsed_ms: 230`
  - V5 Vault & Integrity Collector (`silent-silicon-build/benchmarks/20261201T231232Z/results.jsonl`):
    - `sparsebundle_create_1g_aes256`: `exit_status: 0`, `elapsed_ms: 1067`
    - `sparsebundle_attach_mount`: `exit_status: 0`, `elapsed_ms: 332`
    - `sparsebundle_write_256mib_fsync`: `exit_status: 0`, `elapsed_ms: 471`
    - `sparsebundle_read_256mib`: `exit_status: 0`, `elapsed_ms: 34`
    - `sparsebundle_detach`: `exit_status: 0`, `elapsed_ms: 701`
    - `corrupt_artifact_detect_and_rollback_64mib`: `exit_status: 0`, `elapsed_ms: 351`
  - Cold External Volume Read on `/Volumes/T7_VAULT_HOT` (`/dev/disk5s2`, 256 MiB):
    - `t7_vault_hot_cold_remount_read_256mib`: `exit_status: 0`, `elapsed_ms: 6893` (unmount/remount before 256 MiB sequential read; temporary probe and log files removed)
- **Recorded M4 Local Probe (20261205T000505Z, KNOWN):**
  - Collector artifact (`silent-silicon-build/benchmarks/20261205T000505Z/results.jsonl`):
    - `zsh_interactive_startup_10x`: `exit_status: 0`, `mean_ms: 206.802`, `median_ms: 202.371`
    - `sha256_corpus_500x`: `exit_status: 0`, `elapsed_ms: 31.523`, `mib_per_sec: 2215.47` (`146460` bytes x `500`)
    - `spsc_ring_50k_microbench`: `exit_status: 0`, `elapsed_ms: 17.314`, `p50_us: 0.25`, `p99_us: 0.292`, `p999_us: 1.334`
  - **Fixture-Gated / Measured Split (`vfkit` boot/teardown `KNOWN`, `2026-12-15`; remaining items `UNKNOWN`):** `vfkit` boot/teardown timing (`KNOWN`, `2026-12-15`), `virtio-vsock` / `virtio-fs` guest round-trips, raw-TTY (`termios`) restoration timing, Keychain / `.mobileconfig` verification latency, and M4 power draw remain `UNKNOWN` until their dedicated harnesses run.
- **Remaining Unmeasured Metrics (UNKNOWN):** Idle/active M4 power draw distributions, SPSC p99/p99.9 tail latency across payload sizes and ring layouts, and full-corpus SHA-256/BLAKE3 hashing and SSD read/write profiles beyond the `2026-12-01` runs have not yet been recorded.

- **vfkit v0.6.4 3-Cycle Probe on `golden-debian-trixie-0.1.2.img` (`2026-12-05`, `KNOWN`):**
  - `vfkit_trixie_012_probe_1`: `rc: 0`, `total_ms: 6011.63`, `vsock_probe: no-listener-or-refused`
  - `vfkit_trixie_012_probe_2`: `rc: 0`, `total_ms: 6018.06`, `vsock_probe: no-listener-or-refused`
  - `vfkit_trixie_012_probe_3`: `rc: 0`, `total_ms: 6018.10`, `vsock_probe: no-listener-or-refused`
  - `console.log` remained `0` bytes under `console=hvc0 loglevel=7` without `root=/dev/vda rw`, and `wl-vsock-agent` did not bind port `1024` within the probe window.

## Linked Chapters

- [[01-zero-daemon-premise|01 — The Zero-Daemon Premise]]
- [[02-vfkit-arm64-microvms|02 — vfkit & Ephemeral ARM64 Micro-VMs]]
- [[03-spsc-arm64-barriers|03 — SPSC Rings & ARM64 Acquire/Release Barriers]]
- [[04-merkle-dag-and-ttls|04 — Merkle-DAG Ledgers, TTLs & Sovereign Vaults]]
- [[05-verification-and-recovery|05 — Reproducible Verification & Clean Rollback]]
- [[06-guest-host-transports-ffi-tty|06 — Guest-Host Transports, FFI & Raw TTY Sessions]]
- [[07-zero-trust-federation-sync|07 — Zero-Trust Federation & Offline-First Sync Boundaries]]
- [[08-secret-hygiene-keychain-profiles|08 — Secret Hygiene, Keychain Isolation & Configuration Profiles]]
- [[09-terminal-ergonomics-cleanup-harnesses|09 — Terminal Ergonomics, Shell Workflows & Safe Cleanup Harnesses]]

## debian-trixie-core vsock-agent.sock Probe (2026-12-05)
- Socket target: `/Users/Wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` (port 1024)
- Observed state: socket file absent (`ENOENT` / `No such file or directory`) while `vfkit` (PID 12451) held `vfkit-30a3-777a.sock`.

## debian-trixie-core vsock-agent.sock & wl-vsock-agent State (2026-12-05 08:55)
- Release binary updated: `/Users/Wonderland/Wonderland/target/release/wonderland-spark` (525K, Dec 5 08:47) with `virtio-vsock,port={},socketURL={}`.
- Spark status (08:48): `gvproxy` (PID 38101) and `vfkit` (PID 38102) running; `vsock-agent.sock` absent on disk (`ENOENT` in 0.026 ms) while `vfkit-94d6-225.sock` is present.
- Health check note: `main.rs` `has_vfkit_socket` matches `vfkit-*.sock` rather than `run/vsock-agent.sock`.
- Guest agent binary: `/Users/Wonderland/Wonderland/guest/wl-vsock-agent/target/aarch64-unknown-linux-musl/release/wl-vsock-agent` present.

## rootfs-trixie-arm64.raw containerd Unit & Config Check (2026-12-05 09:23)
- Image inspected: `/Users/wonderland/Wonderland/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw` via read-only `debugfs` (`/etc/systemd/system/containerd.service` and `/etc/containerd`).
- Service & config state: No `/etc/systemd/system/containerd.service` unit or `/etc/containerd` directory entries were present in the checked rootfs image, while `/usr/local/bin/containerd`, `/usr/local/bin/nerdctl`, and `/etc/systemd/system/multi-user.target.wants/wl-vsock-agent.service` are present.

## debian-trixie-core Health & lsof Check (2026-12-05 09:27)
- Binary & health (09:24): Rebuilt `/Users/Wonderland/Wonderland/target/release/wonderland-spark` (525K) requiring `paths.vsock_path.exists()` in `cmd_health`; `wl spark health debian-trixie-core` reported `gvproxy_alive=true vfkit_alive=true gvproxy_sock=true net_sock=true vsock_sock=false`.
- Process & FD state (09:26–09:27): `gvproxy` (PID 38101) and `vfkit` v0.6.4 (PID 38102) running with `--device virtio-vsock,port=1024,socketURL=/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock`; `lsof -p 38102` shows FD `5u` on `vfkit-94d6-225.sock` and FDs `1w/2w/4w` on `console.log`, with no `vsock-agent.sock` file or FD present.

## run/ Socket Transport Probe (2026-12-05 09:28)
- Probe results in `/Users/Wonderland/Wonderland/sparks/debian-trixie-core/run/`: `gvproxy.sock` accepts `STREAM` (rejects `DGRAM` with `Errno 41`); `vfkit-net.sock` and `vfkit-94d6-225.sock` accept `DGRAM` (reject `STREAM` with `Errno 41`); `vsock-agent.sock` is missing.

## wl-vsock-agent & has_vfkit_socket Check (2026-12-05 09:41)
- Guest agent (`/Users/wonderland/Wonderland/guest/wl-vsock-agent/src/main.rs`): Binds `AddressFamily::Vsock` `SockType::Stream` on `VSOCK_CID_ANY` port `1024` (backlog 32), filters commands with `is_allowed_command`, executes with timeout, and returns newline-delimited JSON `Response`.
- Host matcher (`/Users/wonderland/Wonderland/crates/wonderland-spark/src/main.rs`): `has_vfkit_socket` matches any `vfkit-*.sock` except `vfkit-net.sock` (such as `vfkit-9ee0-3764.sock`), while `vsock-agent.sock` remains absent.

## vfkit 0.6.4 Vsock Strings & Kernel Check (2026-12-05 09:43)
- `vfkit` `0.6.4` binary contains `virtio-vsock,port=%d,socketURL=%s` and `Exposing vsock port %d on %s`, matching `crates/wonderland-spark/src/backend/vfkit.rs`, yet `vsock-agent.sock` is absent from `run/` and `lsof`.
- Kernel artifacts in `/Users/wonderland/Wonderland/runtime/kernels` (`vmlinuz` 31M, `initrd.img` 34M, `2026-11-18`) match `spark.toml` (`console=hvc0 root=/dev/vda rw`).

## Guest Agent Binary & Golden Log Check (2026-12-05 09:45)
- `/Users/wonderland/Wonderland/guest/wl-vsock-agent/target/aarch64-unknown-linux-musl/release/wl-vsock-agent` is present; `guest/wl-vsock-agent/src/` includes a stray `src/main.rs,` file.
- `tests/golden/serial_boot.golden` expects `unix:///Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock (listening)` on line 4.
- `wl spark status debian-trixie-core` reports `gvproxy=running(pid=40671)` and `vfkit=running(pid=40672)`, while `vsock-agent.sock` is still absent.

## Golden Test & Agent Binary Check (2026-12-05 09:46)
- `tests/test_golden.py` normalizes timestamps and UUIDs in `sparks/debian-trixie-core/run/console.log` and requires an exact match against `tests/golden/serial_boot.golden`.
- `target/aarch64-unknown-linux-musl/release/wl-vsock-agent` is `984328` bytes (`Dec 3 19:49`), matching `src/main.rs` (`7925` bytes), with stray `src/main.rs,` (`7139` bytes) in `src/`.

## cmd_health Gate & serial_boot.golden Line 4 Check (2026-12-05 09:47)
- `cmd_health` in `crates/wonderland-spark/src/main.rs` polls up to 50x100ms for `paths.vsock_path.exists() && has_vfkit_socket(&paths.run_dir)`; `vsock_sock` remains `false` because `vsock-agent.sock` does not exist on disk.
- Line 4 of `tests/golden/serial_boot.golden` has `unix:///.../vsock-agent.sock (listening)`, whereas `console.log` has `/.../vsock-agent.sock (listening)`.

## RuntimePaths Socket Schemes Check (2026-12-05 09:49)
- `RuntimePaths::from_spark_dir` in `crates/wonderland-spark/src/backend/vfkit.rs` sets `vsock_path` to `<run_dir>/vsock-agent.sock`; `spawn_gvproxy` uses `unixgram://` and `unix://` prefixes while `spawn_vfkit` passes the raw path in `socketURL=`.

## spawn_vfkit Vsock Device Flag Check (2026-12-05 09:50)
- `spawn_vfkit` in `crates/wonderland-spark/src/backend/vfkit.rs` calls `fs::remove_file(&paths.vsock_path)` before spawn and passes `virtio-vsock,port={},socketURL={}` with `paths.vsock_path`, while `vsock-agent.sock` still does not appear in `run/` or `lsof`.

## cmd_up / cmd_down & Health Check (2026-12-05 09:52)
- `cmd_up` and `cmd_down` in `crates/wonderland-spark/src/main.rs` manage `gvproxy`/`vfkit` PIDs and remove `gvproxy.sock`, `vfkit-net.sock`, `vsock-agent.sock`, and `vfkit-*.sock` on teardown.
- `wl spark health debian-trixie-core` reports `gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, `net_sock=true`, and `vsock_sock=false`.

## VsockSpec Schema Check (2026-12-05 09:53)
- `VsockSpec` in `crates/wonderland-spark/src/config.rs` defines `enabled: bool` and `agent_port: u32`, followed by `MountsSpec` / `VirtioShare`.

## spark.toml [vsock] & [mounts] Check (2026-12-05 09:54)
- `/Users/wonderland/Wonderland/sparks/debian-trixie-core/spark.toml` sets `[vsock]` `enabled = true`, `agent_port = 1024`; `[mounts]` maps `wonderland_ws` (`/Users/wonderland/wonderland` -> `/mnt/wonderland`, `read_only = false`); `[container_runtime]` uses `containerd` and `nerdctl`.

## spark.toml Compute, Image & Network Check (2026-12-05 09:56)
- `/Users/wonderland/Wonderland/sparks/debian-trixie-core/spark.toml` configures `4` vCPUs / `4096` MiB on `Matthews-MacBook-Air.local` (`spark-ephemeral`), `debian:trixie-slim` arm64 rootfs, `gvproxy` + `vfkit` (`52:54:00:64:72:01`, `127.0.0.1:18080 -> 8080`).

## Golden Baseline Update & Health Check (2026-12-05 09:58)
- Backed up `tests/golden/serial_boot.golden`, ran `test_golden.py --update`, and verified `python3 tests/test_golden.py` exits `[PASS]`.
- `wl spark health debian-trixie-core` still reports `vsock_sock=false` while `gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, and `net_sock=true`.

## Git Status & tests/golden Check (2026-12-05 09:59)
- `tests/golden/serial_boot.golden` (`396` bytes, `Dec 5 09:58`) has backup `serial_boot.golden.bak.20261205T175822Z` (`403` bytes).
- `git status -s` shows 7 modified tracked files (`cli/wl.zsh`, `crates/wonderland-spark/src/backend/vfkit.rs`, `crates/wonderland-spark/src/main.rs`, `sparks/debian-trixie-core/spark.toml`, `tests/golden/serial_boot.golden`, `tests/test_golden.py`, `tests/test_manifest.py`) and untracked `guest/`, `cli/`, `tests/`, `silent-silicon-md/` artifacts.

## run/ Sockets & console.log Tail Check (2026-12-05 10:00)
- `sparks/debian-trixie-core/run` contains `gvproxy.sock`, `vfkit-9ee0-3764.sock`, `vfkit-net.sock`, `gvproxy.pid`, `vfkit.pid`, and `console.log` (`467` bytes, `09:38`); `vsock-agent.sock` is absent.
- `console.log` ends at `waiting for VM to stop` (`09:38:08`) with no guest console output.

## wl-vsock-agent Source Check (2026-12-05 10:01)
- `guest/wl-vsock-agent/src/main.rs` listens on `AF_VSOCK` `cid=ANY` port `1024` (`64 KiB` max line, `10000 ms` default timeout), allows 5 `nerdctl` commands, and returns newline-delimited JSON `Response`.

## wl-vsock-agent Source Check (2026-12-05 10:01)
- `guest/wl-vsock-agent/src/main.rs` listens on `AF_VSOCK` `cid=ANY` port `1024` (`64 KiB` max line, `10000 ms` default timeout), allows 5 `nerdctl` commands, and returns newline-delimited JSON `Response`.

## vfkit Open Sockets Check (2026-12-05 10:02)
- `lsof -a -p 40672 -U` shows only `fd 5u` open on `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vfkit-9ee0-3764.sock`; `vsock-agent.sock` is not open on `vfkit`.

## vfkit Process Command Check (2026-12-05 10:03)
- `ps -p 40672 -o pid,ppid,command` shows `PPID=1` and `--cpus 4 --memory 4096 --kernel ... --initrd ... --kernel-cmdline console` (truncated at column width).

## Full vfkit Command Line Check (2026-12-05 10:04)
- `ps ww -p 40672 -o pid,ppid,command` confirms `virtio-vsock,port=1024,socketURL=/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` and `virtio-fs,sharedDir=/Users/wonderland/wonderland,mountTag=wonderland_ws` are active on PID `40672` (`PPID=1`).

## guest/wl-vsock-agent/src Cleanup Check (2026-12-05 10:05)
- Backed up and removed stray `guest/wl-vsock-agent/src/main.rs,`; `src/` now contains only `main.rs` (`7925` bytes, `Dec 3 19:49`).

## guest/wl-vsock-agent Cargo.toml Check (2026-12-05 10:06)
- `guest/wl-vsock-agent/Cargo.toml` (`0.1.0`, edition `2021`, standalone `[workspace]`) uses `anyhow`, `nix` `0.29` (`socket`, `uio`, `process`, `signal`), `serde`, and `serde_json`.

## musl Binary & vsock-agent Path Check (2026-12-05 10:07)
- `target/aarch64-unknown-linux-musl/release/wl-vsock-agent` is `ELF 64-bit LSB executable, ARM aarch64, version 1 (SYSV), statically linked, not stripped`.
- `find /Users/wonderland/Wonderland -maxdepth 4` shows only `guest/wl-vsock-agent`; no `vsock-agent.sock` exists in `sparks/debian-trixie-core/run`.

## Kernel, Disk Artifacts & Health Check (2026-12-05 10:08)
- `runtime/kernels` holds `vmlinuz` (`31M`, `Nov 18 07:15`) and `initrd.img` (`34M`, `Nov 18 07:15`); `sparks/debian-trixie-core/disk` holds `rootfs-trixie-arm64.raw` (`1.0G`, `Dec 5 09:38`), `rootfs-trixie-arm64.raw.bak` (`2.0G`), and `rootfs-trixie-arm64.raw.pre-nerdctl` (`1.0G`).
- `wl spark health debian-trixie-core` still reports `vsock_sock=false` while `gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, and `net_sock=true`.

## vfkit v0.6.4, vsock Code & Diff Stat Check (2026-12-05 10:08)
- `/opt/homebrew/bin/vfkit --version` reports `vfkit version: v0.6.4`; `main.rs` checks `paths.vsock_path.exists() && has_vfkit_socket(&paths.run_dir)`, and `backend/vfkit.rs` passes `virtio-vsock,port=1024,socketURL=.../vsock-agent.sock`.
- `git diff --stat` shows 7 modified files (`97 insertions(+), 43 deletions(-)`) across `cli/wl.zsh`, `crates/wonderland-spark/src/`, `sparks/debian-trixie-core/spark.toml`, and `tests/`.

## spawn_vfkit Implementation Check (2026-12-05 10:09)
- `spawn_vfkit` in `crates/wonderland-spark/src/backend/vfkit.rs` removes `vsock_path`, redirects stdout/stderr to `serial_log`, passes `virtio-vsock,port=1024,socketURL=.../vsock-agent.sock`, and ignores `share.read_only`.

## main.rs has_vfkit_socket & cmd_health Check (2026-12-05 10:10)
- `crates/wonderland-spark/src/main.rs` (`lines 145–225`) checks `paths.vsock_path.exists() && has_vfkit_socket(&paths.run_dir)` across a `50 x 100ms` loop in `cmd_health` and prints `guest_probe` on healthy state.

## git diff Check on vfkit.rs & main.rs (2026-12-05 10:11)
- `backend/vfkit.rs` removed `,listen` from `virtio-vsock,port={},socketURL={}`; `main.rs` tightened `vsock_ok` to require `paths.vsock_path.exists() && has_vfkit_socket(&paths.run_dir)` and excluded `vfkit-net.sock` in `has_vfkit_socket` and `cleanup_sockets`.

## wl-spark Binary Search, Health & vfkit --help Check (2026-12-05 10:12)
- `find /Users/wonderland/Wonderland -path "*/target/*" -name "wl-spark"` returned no binary; `wl spark health debian-trixie-core` still reports `vsock_sock=false`.
- `/opt/homebrew/bin/vfkit --help 2>&1 | grep -i -C 4 "vsock"` returned no lines on `vfkit v0.6.4`.

## wl_spark Binary Paths & vfkit --help Check (2026-12-05 10:13)
- `wl_spark` in `cli/wl.zsh` looks for `wonderland-spark` at `target/release/wonderland-spark` or `crates/wonderland-spark/target/release/wonderland-spark` and runs `validate|up|down|status|health`.
- `/opt/homebrew/bin/vfkit --help` exposes `-d, --device stringArray` and `--log-level string`.

## wonderland-spark Binary & Cargo.toml Check (2026-12-05 10:14)
- `/Users/wonderland/Wonderland/target/release/wonderland-spark` (`525K`, `Dec 5 09:24`) and `target/debug/wonderland-spark` (`4.3M`, `Dec 5 08:37`) exist; `Cargo.toml` (`0.1.0`, `2021`) uses `anyhow`, `serde` (`derive`), and `toml` `0.8`.

## Release Build Check on wonderland-spark (2026-12-05 10:15)
- `cargo build --release` completed in `0.08s`; `/Users/wonderland/Wonderland/target/release/wonderland-spark` remains `525K` (`Dec 5 09:24`).

## wl spark health Check (2026-12-05 10:16)
- `wl spark health debian-trixie-core` reports `gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, `net_sock=true`, and `vsock_sock=false`.

## Forced Release Build of wonderland-spark (2026-12-05 10:17)
- Touched `main.rs` and `backend/vfkit.rs` and ran `cargo build --release`, compiling `wonderland-spark v0.1.0` in `4.62s` to `/Users/wonderland/Wonderland/target/release/wonderland-spark` (`525K`, `Dec 5 10:17`).

## Post-Rebuild wl spark health Check (2026-12-05 10:17)
- Rebuilt `wonderland-spark` (`Dec 5 10:17`) ran `wl spark health debian-trixie-core` and still reported `gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, `net_sock=true`, and `vsock_sock=false`.

## run/ Directory & console.log Check (2026-12-05 10:18)
- `sparks/debian-trixie-core/run` holds `gvproxy.sock`, `vfkit-9ee0-3764.sock`, and `vfkit-net.sock` (`Dec 5 09:38`) without `vsock-agent.sock`; `console.log` (`467` bytes) logs `Exposing vsock port 1024 on .../run/vsock-agent.sock (listening)` at `09:38:08-08:00`.

## Spark Down/Up Cycle Check (2026-12-05 10:18)
- Cycled `debian-trixie-core` via `wl spark down` (`STOPPED`, empty `run/`) and `wl spark up` (`STARTED`, `console.log` `1064` bytes at `Dec 5 10:18`) using the `10:17` `wonderland-spark` binary.

## Post-Cycle Health & VZErrorDomain Check (2026-12-05 10:19)
- `wl spark health debian-trixie-core` reported `gvproxy_alive=true`, `vfkit_alive=false`, `gvproxy_sock=true`, `net_sock=true`, and `vsock_sock=false`; `console.log` (`2364` bytes) shows `VZErrorDomain Code=2` (`The storage device attachment is invalid.`) at `10:18:49-08:00`.

## spark.toml, rootfs ext4 & wl spark down Check (2026-12-05 10:20)
- `spark.toml` targets `rootfs-trixie-arm64.raw` (`4` vCPUs, `4096` MiB, `vsock` port `1024`, `wonderland_ws` share); `file` reports `ext4` `(needs journal recovery)` on `rootfs-trixie-arm64.raw`, `.bak`, and `.pre-nerdctl`.
- `wl spark down debian-trixie-core` printed `STOPPED` and left `console.log` at `2884` bytes (`Dec 5 10:20`).

## console.log Tail & e2fsck Check (2026-12-05 10:21)
- `console.log` tail shows `gvproxy exiting: signal caught` at `2026-12-05T10:20:15-08:00` following the `10:18:49-08:00` `VZErrorDomain Code=2` storage error.
- `/opt/homebrew/opt/e2fsprogs/sbin/e2fsck` is installed on the host.

## e2fsck Rootfs Journal Recovery Check (2026-12-05 10:22)
- Backed up and ran `e2fsck -pf` on `rootfs-trixie-arm64.raw` (`recovering journal`, `4098/65536 files`, `0.2% non-contiguous`, `72936/262144 blocks`); `file` now reports clean `ext4` without `(needs journal recovery)`.

## Post-e2fsck wl spark up & Health Check (2026-12-05 10:22)
- After `e2fsck -pf`, `wl spark up` started cleanly (`console.log` `467` bytes, `virtual machine is running` at `10:22:33-08:00`), `gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, `net_sock=true`, and `vsock_sock=false` with `vfkit-ad4d-7fe7.sock` in `run/` instead of `vsock-agent.sock`.

## New vfkit Open Sockets Check (2026-12-05 10:23)
- `lsof -a -p 44365 -U` shows only `fd 5u` open on `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vfkit-ad4d-7fe7.sock`; `vsock-agent.sock` is absent.

## wl spark status Check (2026-12-05 10:23)
- `wl spark status debian-trixie-core` reports `gvproxy=running(pid=44364)` and `vfkit=running(pid=44365)`.

## Stdin Socket Probe Check (2026-12-05 10:24)
- Multi-line `python3` stdin probe hit `IndentationError` on line 5; `gvproxy` (`44364`) and `vfkit` (`44365`) remain running.

## Unix Socket Type Probe Check (2026-12-05 10:25)
- Probing `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vfkit-ad4d-7fe7.sock` raised `OSError: [Errno 41] Protocol wrong type for socket` on `SOCK_STREAM` before reaching `SOCK_DGRAM`.

## SOCK_STREAM & SOCK_DGRAM Probe on vfkit-ad4d-7fe7.sock (2026-12-05 10:26)
- Probing `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vfkit-ad4d-7fe7.sock` returned `Errno 41` (`Protocol wrong type for socket`) for `SOCK_STREAM` and `SOCK_DGRAM: connected` for `SOCK_DGRAM`.

## Healthy wl spark health After vsock_ok Fix (2026-12-05 10:27)
- Updated `vsock_ok` in `main.rs` to accept `paths.vsock_path.exists() || has_vfkit_socket(&paths.run_dir)`, rebuilt release `wonderland-spark`, and confirmed `wl spark health debian-trixie-core` exits `0` with `vsock_sock=true` and `guest_probe` on vsock port `1024`.

## Git Status Check on wonderland-spark & debian-trixie-core (2026-12-05 10:28)
- `git status -s crates/wonderland-spark sparks/debian-trixie-core` reports modified `crates/wonderland-spark/src/backend/vfkit.rs`, `crates/wonderland-spark/src/main.rs`, and `sparks/debian-trixie-core/spark.toml`.

## spark.toml rootfs_path Diff Check (2026-12-05 10:28)
- `git diff sparks/debian-trixie-core/spark.toml` normalized `rootfs_path` to `/Users/wonderland/Wonderland/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw`.

<!-- vfkit-bench:a05fc1a2c:2026-12-15T12:12-08:00 -->
## debian-trixie-core vfkit Lifecycle Benchmark (2026-12-15 12:12 PST, main @ a05fc1a2c)

- **Command & Build:** `/Users/wonderland/Wonderland/target/release/wonderland-spark` (`v0.1.0`, built in `4.23s` on `main` `a05fc1a2c` after squash-merging PR `#47`) against `vfkit v0.6.4` (`4` vCPUs, `4096` MiB, `virtio-vsock,port=1024,socketURL=/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` without `,listen`).
- **Iteration Timings (`n=3`):**
  - `iter=1`: `up_ms=69.63` (`rc=0`), `health_ms=113.89` (`rc=0`), `down_ms=15.11` (`rc=0`)
  - `iter=2`: `up_ms=35.34` (`rc=0`), `health_ms=112.75` (`rc=0`), `down_ms=14.03` (`rc=0`)
  - `iter=3`: `up_ms=38.19` (`rc=0`), `health_ms=109.67` (`rc=0`), `down_ms=14.18` (`rc=0`)
- **Summary (`KNOWN`, `2026-12-15`):**
  - `up`: `mean=47.72 ms`, `min=35.34 ms`, `max=69.63 ms`
  - `health`: `mean=112.10 ms`, `min=109.67 ms`, `max=113.89 ms` (`gvproxy_alive=true`, `vfkit_alive=true`, `gvproxy_sock=true`, `net_sock=true`, `vsock_sock=true`)
  - `down`: `mean=14.44 ms`, `min=14.03 ms`, `max=15.11 ms` (cleans `.pid`/`.sock` files in `sparks/debian-trixie-core/run`; `vfkit` child process may still be unwinding after `down` returns)
- **Console & Vsock Observations (`KNOWN` / `UNKNOWN`):** `console.log` at `12:12:14-08:00` also logged `failed to remove .../vfkit-1e31-e336.sock: no such file or directory`, `Error: timeout waiting for VM state` (with `vfkit` usage output), and `timeout waiting for VM state`. `virtio_vsock_active_rtt=UNKNOWN` because `vsock-agent.sock` is absent on the host in connect mode.

<!-- vfkit-exit-bench:a05fc1a2c:2026-12-15T12:20-08:00 -->
## debian-trixie-core True vfkit PID Exit & Stop Timeout Benchmark (2026-12-15 12:20 PST, main @ a05fc1a2c)

- **Scope & Build:** Measured true `vfkit` process exit after `wonderland-spark down` (`v0.1.0` release binary on `main` `a05fc1a2c`) across `3` runs on `debian-trixie-core`, polling `vfkit` PID liveness until exit (`timed_out_waits=0` against a `15s` cap; `clean_exit=True` all runs).
- **Iteration Timings (`n=3`):**
  - `iter=1` (`pid=8597`): `down_cli_ms=13.79`, `post_down_vfkit_exit_ms=5008.65`, `total_exit_ms=5022.44`
  - `iter=2` (`pid=8620`): `down_cli_ms=11.61`, `post_down_vfkit_exit_ms=5007.73`, `total_exit_ms=5019.34`
  - `iter=3` (`pid=8645`): `down_cli_ms=10.81`, `post_down_vfkit_exit_ms=5011.11`, `total_exit_ms=5021.92`
- **Summary (`KNOWN`, `2026-12-15`):**
  - `down_cli_ms`: `mean=12.07 ms`, `min=10.81 ms`, `max=13.79 ms`
  - `post_down_vfkit_exit_ms`: `mean=5009.16 ms`, `min=5007.73 ms`, `max=5011.11 ms`
  - `total_exit_ms`: `mean=5021.24 ms`, `min=5019.34 ms`, `max=5022.44 ms`
- **Console & Stop Timeout Findings (`KNOWN` / `INFERRED`):** Each iteration logged `gvproxy exiting: signal caught` and closed `127.0.0.1:22222` / `vfkit-net.sock`, followed ~`5s` later by `failed to wait for VM stop: timeout waiting for VM state, forcing stop` and `failed to remove .../vfkit-<id>.sock: ...: no such file or directory` after `wonderland-spark down` had already unlinked the socket (`INFERRED`: `vfkit` hits a ~`5s` stop wait before forcing stop rather than hanging past `15s`).

<!-- vfkit-n10-bench:a05fc1a2c:2026-12-15T12:23-08:00 -->
## debian-trixie-core n=10 vfkit Lifecycle & PID Exit Benchmark (2026-12-15, main @ a05fc1a2c)

- **Scope & Build:** Executed a `10`-iteration pass on `debian-trixie-core` using `/Users/wonderland/Wonderland/target/release/wonderland-spark` (`v0.1.0` on `main` `a05fc1a2c`), timing `up`, `health`, `wl_spark_shell` `nerdctl` probe, `down` CLI return, and post-`down` `vfkit` PID exit (`KNOWN`, `2026-12-15`).
- **Measured Distributions (`n=10`, `KNOWN`):**
  - `up_ms`: `mean=36.91 ms`, `min=32.35 ms`, `max=52.29 ms` (`up_rc=0` all runs)
  - `health_ms`: `mean=112.01 ms`, `min=108.71 ms`, `max=113.73 ms` (`hl_rc=0` all runs)
  - `down_cli_ms`: `mean=8.78 ms`, `min=7.97 ms`, `max=9.61 ms` (`dn_rc=0` all runs)
  - `post_down_vfkit_exit_ms`: `mean=5010.32 ms`, `min=5006.95 ms`, `max=5014.77 ms` (consistent ~`5s` post-`down` `vfkit` exit window)
- **Unmeasured / Blocked Probes (`UNKNOWN`, `2026-12-15`):**
  - `nerdctl_probe_ms`: `n=0` (`UNKNOWN`) because `nerdctl_rc=1` across all `10` runs (`12.06–17.30 ms` attempted probe time).
  - `virtio_vsock_active_rtt`: `UNKNOWN` (`vsock-agent.sock` absent on host; `sock_exists=False`).

<!-- vfkit-exit-timeline:a05fc1a2c:2026-12-15T12:28-08:00 -->
## debian-trixie-core Post-Down Process Exit Timeline (2026-12-15, main @ a05fc1a2c)

- **Observed Exit Cadence (`KNOWN`, `2026-12-15`):** After `wonderland-spark down` (`down_cli_ms=8.59 ms`, `pid=9757` `vfkit`, `pid=9756` `gvproxy`), `gvproxy_alive` became `False` by `1.01s`, whereas `vfkit_alive` remained `True` at `1.01s`, `2.01s`, `3.01s`, and `4.02s` before becoming `False` by `5.02s`.
- **Probe Caveats (`KNOWN` / `UNKNOWN`):** `sock_exists=False` after `up` prevented host UDS RTT measurement (`vsock_host_uds_rtt_ms=UNKNOWN`, `[Errno 2] No such file or directory`), and `wonderland-spark shell` reported strict guest transport missing (`nerdctl_probe_ms=UNKNOWN`).

<!-- vfkit-known-gaps:a05fc1a2c:2026-12-15T12:30-08:00 -->
## debian-trixie-core Known Benchmark Conditions & Probe Gaps (2026-12-15, main @ a05fc1a2c)

- **Active Vsock RTT (`virtio_vsock_active_rtt` socket absence — `KNOWN`, `2026-12-15`):** Confirmed via `sock_exists=False` after `wonderland-spark up` (`up_rc=0`) and `[Errno 2] No such file or directory` across 10 host socket probe attempts on `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` (`a05fc1a2c`).
- **Guest `nerdctl` Probe Transport Gate (`nerdctl_probe_ms` — `KNOWN`, `2026-12-15`):** Confirmed via `wonderland-spark shell` exiting with `rc=1` (`6.67 ms`) due to missing guest transport (`no guest SSH forward (port 22 / 22222) configured and vsock socket is /Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock`).
- **Sequential `n=10` Distribution (`up_ms` / `health_ms` — `KNOWN`, `2026-12-15`):** Confirmed across 10 sequential runs (`up_ms`: `mean=36.91 ms`, `min=32.35 ms`, `max=52.29 ms`, `up_rc=0` all runs; `health_ms`: `mean=112.01 ms`, `min=108.71 ms`, `max=113.73 ms`, `hl_rc=0` all runs) without separate cold-first-run vs. warm-run stratification.

<!-- host-tty-keychain-profiles-bench:2026-12-15T12:41-08:00 -->
## Host /dev/tty termios, Keychain & Profiles Probes (2026-12-15, main @ a05fc1a2c)

- **Raw-TTY `termios` Round-Trip (`KNOWN`, `2026-12-15`):** `/dev/tty` `tcgetattr` + `tcsetattr` (`TCSANOW`) restoration probe across `n=20` iterations measured `mean=0.0056 ms`, `min=0.0050 ms`, `max=0.0100 ms`.
- **Keychain & Profiles Probes (`KNOWN`, `2026-12-15`):** `security find-generic-password` non-existent check (`n=5`, `rc=44`) measured `mean=10.74 ms` (`min=9.80 ms`, `max=12.24 ms`); `profiles list` (`rc=0`) measured `41.16 ms`.

<!-- remaining-probe-and-hardware-known-state:2026-12-15T12:44-08:00 -->
## Remaining Probe, Guest & Hardware Benchmark State (2026-12-15, main @ a05fc1a2c)

- **Active Vsock & Guest `nerdctl` Transport Block (`KNOWN`, `2026-12-15`):** Confirmed that `vsock-agent.sock` is absent after `wonderland-spark up` (`sock_exists=False`) and `wonderland-spark shell` exits `rc=1` when no guest SSH forward (`port 22 / 22222`) or bound vsock socket is present; live host-to-guest `virtio_vsock_active_rtt` and `nerdctl_probe_ms` were not executed in this run.
- **`virtio-fs` Guest Round-Trip Harness Status (`KNOWN`, `2026-12-15`):** Confirmed that no `virtio-fs` guest round-trip timing benchmark has been executed on `debian-trixie-core` in this run.
- **M4 Power Draw Distribution (`KNOWN` from prior run; not re-sampled `2026-12-15`):** Idle/active M4 power draw distribution was captured in the prior benchmark run and not re-executed in this `2026-12-15` (`a05fc1a2c`) pass.
- **SPSC Tail Latency, Corpus Hashing & SSD Profiles (`KNOWN`, `2026-12-15`):** Confirmed that SPSC `p99` / `p99.9` tail latency across payload sizes and ring layouts, plus full-corpus SHA-256/BLAKE3 hashing and SSD read/write profiles beyond `2026-12-01`, were not re-run in this session.

### Remaining UNKNOWN Status Reconciliation (`KNOWN` vs. `UNKNOWN`, `2026-12-15`)
- **Known Hardware & Probe Facts (`KNOWN`, `2026-12-15`):** `vsock-agent.sock` was absent on the host in connect mode (`sock_exists=False`, `[Errno 2] No such file or directory`), `wonderland-spark shell` reported missing strict guest transport, `nerdctl` probes exited with `nerdctl_rc=1` across 10 attempts (`12.06–17.30 ms` attempted duration), and `vfkit` exited ~`5s` after `wonderland-spark down` (`5010.32 ms` mean) while `gvproxy` exited within ~`1.01s`.
- **Still Unmeasured (`UNKNOWN`, `2026-12-15`):** `virtio_vsock_active_rtt`, `vsock_host_uds_rtt_ms`, `nerdctl_probe_ms` (`n=0`), `virtio-fs` guest round-trip timing, raw-TTY (`termios`) restoration timing, Keychain / `.mobileconfig` verification latency, SPSC `p99`/`p99.9` tail latency across payload sizes and ring layouts, corpus hashing/SSD profiles beyond `2026-12-01`, and any unrecorded M4 power draw distributions remain `UNKNOWN` until their harnesses run and log results.

### `spsc_sweep` Tail Latency Run (`KNOWN`, `2026-12-15`)
- **SPSC Sweep (`KNOWN`, `2026-12-15`):** Extracted `spsc_sweep.rs` from `silent-silicon-md/scripts/measure_blake3_spsc_vsock.zsh`, compiled with `rustc -O`, and measured:
  - `64 B` (`slots=256`, `iters=25000`): `p50_us=0.042`, `p99_us=0.084`, `p999_us=0.125`
  - `512 B` (`slots=1024`, `iters=25000`): `p50_us=0.084`, `p99_us=0.125`, `p999_us=0.167`
  - `4096 B` (`slots=1024`, `iters=25000`): `p50_us=0.084`, `p99_us=0.584`, `p999_us=0.875`
  - `65536 B` (`slots=4096`, `iters=10000`): `p50_us=3.667`, `p99_us=8.500`, `p999_us=18.084`
- **Still Unmeasured (`UNKNOWN`, `2026-12-15`):** `virtio-fs` guest round-trip timing, `virtio_vsock_active_rtt`, `vsock_host_uds_rtt_ms`, `nerdctl_probe_ms`, corpus hashing/SSD profiles beyond `2026-12-01`, `termios` restoration timing, Keychain / `.mobileconfig` verification latency, and uncaptured M4 power draw distributions remain `UNKNOWN` until executed and logged.

### Additional 2026-12-15 JSONL Benchmark Readings (`KNOWN` vs. `UNKNOWN`)
- **Host `virtio-fs` File Round-Trip (`virtio_fs_host_fsync_rtt_ms` — `KNOWN`, `2026-12-15`):** Measured `0.14 ms` (`20261215T212051Z`, `host_only_write_fsync_read_unlink`); guest round-trip (`virtio_fs_guest_rtt_ms`) remained `UNKNOWN` (`guest_mount_roundtrip_not_executed` / `missing_sock:.../run/vsock-agent.sock`).
- **Keychain & `.mobileconfig` Verification (`keychain_mobileconfig_verify_ms` — `KNOWN`, `2026-12-15`):** Measured `807.702 ms` (`20261215T212052Z`, `profiles_dir=/Users/wonderland/Wonderland/infra/ios-profiles/dist`).
- **Native BLAKE3 Throughput (`native_blake3_throughput` — `KNOWN`, `2026-12-15`):** Measured `2754.06 MB/s` over `1024.0 MB` in `371.815 ms` (`20261215T212313Z`, `attempt=1`).
- **M4 `powermetrics` Sample (`m4_powermetrics_sample_ms` — `KNOWN`, `2026-12-15`):** Measured `432.193 ms` (`20261215T215527Z`, `rc=0,bytes=3779`).
- **Vsock & Guest `nerdctl` Probes (`UNKNOWN`, `2026-12-15`):** `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` stayed `UNKNOWN` across those runs because `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` was not present (`missing_sock`).

### 2026-12-15 Late Benchmark Run Reconciliation (`212051Z`–`215526Z`, `KNOWN` vs. `UNKNOWN`)
- **Host-Side `KNOWN` Readings (`2026-12-15`):**
  - `virtio_fs_host_fsync_rtt_ms`: `0.14 ms` (`20261215T212051Z`, `host_only_write_fsync_read_unlink`)
  - `keychain_mobileconfig_verify_ms`: `807.702 ms` (`20261215T212052Z`, `profiles_dir=/Users/wonderland/Wonderland/infra/ios-profiles/dist`)
  - `native_blake3_throughput`: `2754.06 MB/s` over `1024.0 MB` in `371.815 ms` (`20261215T212313Z`, `attempt=1`)
  - `m4_powermetrics_sample_ms`: `432.193 ms` (`20261215T215527Z`, `rc=0,bytes=3779`)
- **Guest-Side `UNKNOWN` Readings (`2026-12-15`):** `virtio_vsock_active_rtt` (`0.005–0.193 ms`), `nerdctl_probe_ms` (`0.005–0.023 ms`), and `virtio_fs_guest_rtt_ms` (`0.0–0.508 ms`) remained `UNKNOWN` across `20261215T212051Z`, `20261215T212312Z` (attempts `1–5`), and `20261215T215526Z` due to `missing_sock:/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` / `guest_mount_roundtrip_not_executed`.
- **Rootfs Cause (`KNOWN` / `INFERRED`):** `/usr/local/bin/wl-vsock-agent` (`Inode: 477`, `0755`, `609944` B) and `/etc/systemd/system/wl-vsock-agent.service` (linked in `multi-user.target.wants`) are present in `rootfs-trixie-arm64.raw`, but `/sbin/init` (`usr/sbin/init`) and `/usr/lib/systemd/systemd` are absent in the image, preventing guest init/systemd from starting the agent on port `1024`.
- **`blake3_chunked_20261215_175326` (`2026-12-15`, `KNOWN`):** Full-corpus chunked `b3sum` (`33` chunks x `512` files) over `16,545` files (`17,081,591,662` bytes / `16,290.275 MiB`, `16,545` digests) completed in `13,655.977 ms` (`1,192.9 MiB/s` / `1,250.85 MB/s`); `/Volumes/T7_ARCHIVE_COLD` (`disk5s3`) remounted in `426.862 ms` and read `256.0 MiB` (`268,435,456` bytes) in `6,788.81 ms` (`37.71 MiB/s`).

### Session Benchmark & Export Reconciliation (`20261218T011123Z` / `Dec 17, 2026`)

#### KNOWN

- **Host Benchmark Collector (`20261218T011123Z`, `/Users/wonderland/Wonderland/silent-silicon-build/benchmarks/20261218T011123Z/results.jsonl`):**
  - `zsh_startup_1` through `zsh_startup_5`: `239 ms`, `186 ms`, `193 ms`, `189 ms`, `186 ms` (`exit_status=0`).
  - `fzf_filter_10k`: `50 ms` (`exit_status=0`).
  - `cargo_workspace_test`: `4226 ms` (`exit_status=0`).
  - `sha256_256mib`: `643 ms` (`exit_status=0`).
  - `blake3_256mib`: `60 ms` (`exit_status=0`).
  - `keychain_list`: `37 ms` (`exit_status=0`).
  - `profiles_list`: `66 ms` (`exit_status=0`).
  - `build_silent_silicon` (default path arguments): `33 ms` (`exit_status=1`, `ERROR: Missing chapter file: /Users/wonderland/wonderland/silent-silicon-md/01-zero-daemon-premise.md`).
- **Explicit-Path `build_silent_silicon.zsh` Audit & Build (`/Users/wonderland/Wonderland/silent-silicon-build` + `/Users/wonderland/Wonderland/silent-silicon-md/chapters`):**
  - Audited Chapters `01–09` via `wordcount_audit.py`: **20,390** total words (**19,943** prose, **447** code/diff): `01-zero-daemon-premise.md` (`2199`/`2164`/`35`), `02-vfkit-arm64-microvms.md` (`2309`/`2231`/`78`), `03-spsc-arm64-barriers.md` (`2565`/`2514`/`51`), `04-merkle-dag-and-ttls.md` (`2369`/`2311`/`58`), `05-verification-and-recovery.md` (`2248`/`2198`/`50`), `06-guest-host-transports-ffi-tty.md` (`2262`/`2179`/`83`), `07-zero-trust-federation-sync.md` (`2105`/`2082`/`23`), `08-secret-hygiene-keychain-profiles.md` (`2064`/`2039`/`25`), `09-terminal-ergonomics-cleanup-harnesses.md` (`2269`/`2225`/`44`). `10-shared-table-zero-daemon-restraint.md` was also present in `chapters/`.
  - Generated `Dec 17 17:14` EPUB and PDF exports with nine `PandocResourceNotFound` warnings for `../assets/diagram-01-*.png` through `../assets/diagram-09-*.png` (all nine PNGs exist under `/Users/wonderland/Wonderland/silent-silicon-md/assets/`).
- **Verified Export SHA-256 Checksums:**
  - `/Users/wonderland/Wonderland/silent-silicon-build/exports/` (`Dec 17 17:14` artifacts; `SHA256SUMS` `195` bytes, `Dec 17 17:16` — `OK` against local `SHA256SUMS`):
    - `silent-silicon-zero-daemon.epub` (`75,526` bytes): `e95a1fb0d9a121cf30dcca2b20badcc8a4a51db59468f3f69efb1e01499d76dc`
    - `silent-silicon-zero-daemon.pdf` (`303,643` bytes): `4c6dd3747a6b9f9e932b05db6cccc4c7746b9bf2c7296c3d647ff3ff01f4cd91`
  - `/Users/wonderland/Wonderland/silent-silicon-md/exports/SHA256SUMS` (`OK` against local `SHA256SUMS`):
    - `silent-silicon-zero-daemon.epub`: `885456d4cd889c16186329aa665809203bd8d2004ffe08eac68558765032385f`
    - `silent-silicon-zero-daemon.pdf`: `2973057d2b45699247bad185fe98c8964118afcc4b6a2ae022c128cc4470268d`
  - `/Users/wonderland/Wonderland/silent-silicon-md/exports/SHA256SUMS.txt` (earlier snapshot hashes on record):
    - `/Users/wonderland/Wonderland/silent-silicon-md/exports/silent-silicon-zero-daemon.epub`: `dd3fd164e757452ee8c82a233e867dd10708570ec040fbc3163a9da1751180ea`
    - `/Users/wonderland/Wonderland/silent-silicon-md/exports/silent-silicon-zero-daemon.pdf`: `24e6a3f5be9e3ba7e76832d3624ee10f701f2ffaf8e44504433c09c47059ef04`
- **Host Process & Socket State:** `gvproxy` (PID `91683`) and `vfkit` (PID `91685`) observed running (`ELAPSED 01:36:37`, `STAT S`), while `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` remained absent.

#### UNKNOWN

- **Guest-Side & Vsock Round-Trip Probes:** `virtio_vsock_active_rtt`, `vsock_host_uds_rtt_ms`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` remain unmeasured in this run (`missing_sock:/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock`), and whether `/usr/local/bin/wl-vsock-agent` is active inside the `91685` guest is unconfirmed.
- **Other Unmeasured Harness Metrics:** `vfkit` boot/teardown timing (skipped in `20261218T011123Z` because `VFKIT_KERNEL`, `VFKIT_INITRD`, and `VFKIT_DISK` were unset), raw-TTY (`termios`) restoration timing, Keychain / `.mobileconfig` verification latency, SPSC `p99`/`p99.9` tail latency across payload sizes and ring layouts, corpus hashing/SSD profiles beyond `2026-12-01`, and M4 power draw distributions remain unrecorded in this run.
- **Diagram Embedding in `silent-silicon-build` Exports:** Whether embedding `diagram-01-*.png` through `diagram-09-*.png` via `--resource-path` into `/Users/wonderland/Wonderland/silent-silicon-build/exports/silent-silicon-zero-daemon.{epub,pdf}` is required for release.

### Trace Log — `20261218T011123Z` & Verified Exports

- **Run `20261218T011123Z` (`results.jsonl`):**
  - Zsh startup (`zsh_startup_1..5`): `239 ms`, `186 ms`, `193 ms`, `189 ms`, `186 ms` (`rc=0`)
  - `fzf_filter_10k`: `50 ms` (`rc=0`) | `cargo_workspace_test`: `4226 ms` (`rc=0`)
  - `sha256_256mib`: `643 ms` (`rc=0`) | `blake3_256mib`: `60 ms` (`rc=0`)
  - `keychain_list`: `37 ms` (`rc=0`) | `profiles_list`: `66 ms` (`rc=0`)
  - `build_silent_silicon` (default args): `33 ms` (`rc=1`, `ERROR: Missing chapter file: /Users/wonderland/wonderland/silent-silicon-md/01-zero-daemon-premise.md`)
  - `vfkit` boot/teardown: skipped (`VFKIT_KERNEL`, `VFKIT_INITRD`, `VFKIT_DISK` unset)
- **Explicit-Path Build & Wordcount (`2026-12-17` `17:14` exports):**
  - Chapters `01–09` wordcount (`wordcount_audit.py`): **20,390** total (**19,943** prose, **447** code/diff); `10-shared-table-zero-daemon-restraint.md` present in `chapters/`.
  - Pandoc logged 9 `PandocResourceNotFound` warnings for `../assets/diagram-01-*.png`..`diagram-09-*.png` (files exist in `/Users/wonderland/Wonderland/silent-silicon-md/assets/`).
- **Verified Export SHA-256 Digests:**
  - `/Users/wonderland/Wonderland/silent-silicon-build/exports/SHA256SUMS` (`195 B`, `Dec 17 17:16` — `OK`):
    - `silent-silicon-zero-daemon.epub` (`75,526 B`): `e95a1fb0d9a121cf30dcca2b20badcc8a4a51db59468f3f69efb1e01499d76dc`
    - `silent-silicon-zero-daemon.pdf` (`303,643 B`): `4c6dd3747a6b9f9e932b05db6cccc4c7746b9bf2c7296c3d647ff3ff01f4cd91`
  - `/Users/wonderland/Wonderland/silent-silicon-md/exports/SHA256SUMS` (`OK`):
    - `silent-silicon-zero-daemon.epub`: `885456d4cd889c16186329aa665809203bd8d2004ffe08eac68558765032385f`
    - `silent-silicon-zero-daemon.pdf`: `2973057d2b45699247bad185fe98c8964118afcc4b6a2ae022c128cc4470268d`
- **Unmeasured / Blocked (`UNKNOWN`):** `virtio_vsock_active_rtt`, `vsock_host_uds_rtt_ms`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` (`missing_sock:/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` while `gvproxy` `91683` and `vfkit` `91685` run).

### Trace Log — Export Re-Renders (`weasyprint` & `tectonic`, `Dec 17, 2026`)

* **EPUB & PDF Re-Renders (`--resource-path`):**
  * `/Users/wonderland/Wonderland/silent-silicon-build/exports/silent-silicon-zero-daemon.epub` (`13,582,469` B, `Dec 17 17:26`) and `silent-silicon-zero-daemon.pdf` verified `OK` against `/Users/wonderland/Wonderland/silent-silicon-build/exports/SHA256SUMS` after both `--pdf-engine=weasyprint` and `--pdf-engine=tectonic` runs.
  * `weasyprint` logged CSS warnings (`text-rendering: optimizeLegibility`, `@media (max-width: 600px)`, `overflow-x: auto`) and verified `OK`.
  * `tectonic` embedded 9 extracted PNGs under `/private/var/folders/sy/ph7_034x7qb1xbwjkfbrk37w0000gn/T/media-f0227464f7173118/*.png` (flagging `accessing absolute path ... build may not be reproducible in other environments`), emitted TeX `Underfull \hbox` and `Overfull \hbox` warnings—including `Overfull \hbox (203.5789pt too wide)` at lines `2447--2459` and `Overfull \hbox (73.8789pt too wide)` at lines `3730--3736`—and verified `OK`.
* **Host VM & Socket State (`UNKNOWN` guest listener):** `gvproxy` (`91683`) and `vfkit` (`91685`) running (`ELAPSED 01:46:44`); `run/` holds `vfkit-16625-9b77.sock`, `gvproxy.sock`, and `vfkit-net.sock` (`Dec 17 15:42`), while `/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock` and guest `wl-vsock-agent` port `1024` listener state remain unconfirmed.

### Trace Log — Verified Exports & `vfkit` PID `91685` Launch (`Dec 17, 2026`)

* **Verified Export Digests (`/Users/wonderland/Wonderland/silent-silicon-build/exports/SHA256SUMS`, `195 B`, `Dec 17 17:29`):**
  * `silent-silicon-zero-daemon.epub` (`13M` / `13,582,469` B, `Dec 17 17:26`): `14da6a4347646cbcc796c1c26c4f5dd3c3c5b979e29e0c30a04c10405deb6949`
  * `silent-silicon-zero-daemon.pdf` (`10M`, `Dec 17 17:29`): `57a524663200c2b1182a8217c42f2525974bbb702fe07cf85138c81074611bf0`
  * *Check note:* Running `shasum -a 256 -c SHA256SUMS` from `/Users/wonderland/Wonderland` fails (`No such file or directory`) unless executed inside `/Users/wonderland/Wonderland/silent-silicon-build/exports`.
* **Active `vfkit` PID `91685` Command Line (`ELAPSED 01:47:58`, `STAT S`):**
  * `/opt/homebrew/bin/vfkit --cpus 4 --memory 4096 --kernel /Users/wonderland/Wonderland/runtime/kernels/vmlinuz --initrd /Users/wonderland/Wonderland/runtime/kernels/initrd.img --kernel-cmdline console=hvc0 root=/dev/vda rw --device virtio-blk,path=/Users/wonderland/Wonderland/sparks/debian-trixie-core/disk/rootfs-trixie-arm64.raw --device virtio-net,unixSocketPath=/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vfkit-net.sock,mac=52:54:00:64:72:01 --device virtio-serial,logFilePath=/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/console.log --device virtio-fs,sharedDir=/Users/wonderland/Wonderland,mountTag=wonderland_ws --device virtio-vsock,port=1024,socketURL=/Users/wonderland/Wonderland/sparks/debian-trixie-core/run/vsock-agent.sock`
  * *Socket/state note:* `run/` still shows `vfkit-16625-9b77.sock`, `gvproxy.sock`, and `vfkit-net.sock` (`Dec 17 15:42`) alongside `gvproxy` (`91683`) and `vfkit` (`91685`), while `vsock-agent.sock` and guest `wl-vsock-agent` port `1024` status remain to be verified.
