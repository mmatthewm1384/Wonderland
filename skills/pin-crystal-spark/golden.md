# Golden Baseline (pin-crystal-spark)

- **KNOWN:** `Crystal` provides content-addressed `SHA-256` and `BLAKE3` Merkle-DAG storage (`verify_ledger.py`); `Spark` runs isolated `linux/arm64` micro-VMs via `vfkit` and `gvproxy` with a Rust `AF_VSOCK` port `1024` guest agent (`wl-vsock-agent`) and LUKS2-encrypted `ext4` data volumes.
- **KNOWN:** On branch `feat/wonderland-consolidation-20261211`, commit `ff76710f7` added conditional skips when Spark RootFS assets are absent locally.
- **UNKNOWN:** Exact on-disk presence and `SHA-256` digest of local Spark RootFS/kernel images on the current workstation.
