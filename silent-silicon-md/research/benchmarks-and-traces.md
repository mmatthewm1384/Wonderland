# Benchmarks, Traces & Hardware Notes (Local)

- **vfkit v0.6.4 3-Cycle Probe on `golden-debian-trixie-0.1.2.img` (`2026-12-05`, `KNOWN`):**
  - `vfkit_trixie_012_probe_1`: `rc: 0`, `total_ms: 6011.63`, `vsock_probe: no-listener-or-refused`
  - `vfkit_trixie_012_probe_2`: `rc: 0`, `total_ms: 6018.06`, `vsock_probe: no-listener-or-refused`
  - `vfkit_trixie_012_probe_3`: `rc: 0`, `total_ms: 6018.10`, `vsock_probe: no-listener-or-refused`
  - `console.log` remained `0` bytes under `console=hvc0 loglevel=7` without `root=/dev/vda rw`, and `wl-vsock-agent` did not bind port `1024` within the probe window.

## Closeout Ledger: `silent-silicon-v1.0.0-post-pr54` (2026-12-19)

- **Release Tag / Branch:** `silent-silicon-v1.0.0-post-pr54` on `main` (`e469569cc`) — **KNOWN**
- **Exports Digest Verification:** `exports/silent-silicon-zero-daemon.epub: OK`, `exports/silent-silicon-zero-daemon.pdf: OK` (`shasum -a 256 -c SHA256SUMS`) — **KNOWN**
- **Guest Image Provenance Note:** `golden-debian-trixie-0.1.4.img` (`1a77f249432aecda9317e152f463333c7c67dd4fc9de34e5da529f6434bb6efe`) and its `0.1.4` candidate/provenance/rules entries in `config/wonderland/environments/MANIFEST.sha256` are verified `OK`; however, all 3 probe runs below executed against `golden-debian-trixie-0.1.2.img` because the benchmark scripts still prioritize `0.1.2.img` — **KNOWN**
- **JSONL Validation Summary:** `runs=3 rows=11 failures=0` (`10` `KNOWN`, `1` `UNKNOWN`) — **KNOWN**

| Run Timestamp | Probe | Epistemic Status | Exit | Elapsed (ms) | Key Telemetry |
| --- | --- | --- | --- | ---: | --- |
| `20261219T221217Z` | `readonly_host_preflight` | `KNOWN` | `0` | `54` | `active_vfkit_procs=0`, `active_gvproxy_procs=0`, `mount_entries=13` |
| `20261219T221217Z` | `vfkit_fixture_check` | `KNOWN` | `0` | `16` | `vfkit=/opt/homebrew/bin/vfkit`, `guest_image=golden-debian-trixie-0.1.2.img` |
| `20261219T221217Z` | `termios_raw_restore` | `KNOWN` | `0` | `23` | `tty_device=/dev/ttys009` |
| `20261219T221217Z` | `keychain_list_read_only` | `KNOWN` | `0` | `21` | `tool=security` |
| `20261219T221217Z` | `virtio_vsock_runtime_probe` | `KNOWN` | `0` | `1107` | `spark_src_present=true`, `vsock_agent_src_present=true`, `wl_cli_executable=true`, `vsock_socket_matches=2` |
| `20261219T221412Z` | `spsc_workspace_sweep` | `KNOWN` | `0` | `704` | `workspace_dir=/Users/wonderland/Wonderland/crates` |
| `20261219T221412Z` | `manuscript_corpus_sha256` | `KNOWN` | `0` | `80` | `md_files=11`, `total_bytes=82966`, `hash_elapsed_ms=2.098` |
| `20261219T221412Z` | `vfkit_trixie_boot_sigterm` | `KNOWN` | `0` | `6036` | `guest_image=golden-debian-trixie-0.1.2.img` |
| `20261219T221419Z` | `merkle_dag_corpus_lineage` | `KNOWN` | `0` | `295` | `blake3_cli`, `file_count=32`, `total_bytes=469035`, `build_ms=191.494`, `verify_ms=0.007`, `2.34 MiB/s`, tip `cb15e86fa9c4748fd23f4b344256303ba37d7249fd8d3ac30c482eda6ffd4afb` |
| `20261219T221419Z` | `spsc_arm64_tail_scaling` | `KNOWN` | `0` | `703` | `256/64B` p50 `0.042` / p99 `0.084` / p999 `0.084` µs; `1024/512B` `0.084`/`0.125`/`0.209`; `1024/4096B` `0.083`/`0.666`/`0.875`; `4096/65536B` `3.792`/`8.292`/`17.125` µs |
| `20261219T221419Z` | `virtio_vsock_active_rtt` | `UNKNOWN` | `0` | `9347` | `reason=vsock_socket_not_bound_or_guest_listener_inactive` |
