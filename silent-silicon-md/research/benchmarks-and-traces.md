# Benchmarks, Traces & Hardware Notes (Local)

- **vfkit v0.6.4 3-Cycle Probe on `golden-debian-trixie-0.1.2.img` (`2026-12-05`, `KNOWN`):**
  - `vfkit_trixie_012_probe_1`: `rc: 0`, `total_ms: 6011.63`, `vsock_probe: no-listener-or-refused`
  - `vfkit_trixie_012_probe_2`: `rc: 0`, `total_ms: 6018.06`, `vsock_probe: no-listener-or-refused`
  - `vfkit_trixie_012_probe_3`: `rc: 0`, `total_ms: 6018.10`, `vsock_probe: no-listener-or-refused`
  - `console.log` remained `0` bytes under `console=hvc0 loglevel=7` without `root=/dev/vda rw`, and `wl-vsock-agent` did not bind port `1024` within the probe window.
