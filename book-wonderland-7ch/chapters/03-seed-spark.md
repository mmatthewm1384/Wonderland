# Chapter 3 — Seed & Spark: Immutable Images and Honest Silences

> Epistemic Anchor: `KNOWN` for `golden-debian-trixie-0.1.4.img` digest; `UNKNOWN` for `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms`.

## 3.1 What a Golden Seed Actually Means (~1,400 words)
<!-- Diagram: ../assets/diagrams/fig-03-seed-digest-chain.svg -->
- Why a Golden Seed is a proven artifact, not a mutable starter VM.
- Verifying `golden-debian-trixie-0.1.4.img` (`1a77f249432aecda9317e152f463333c7c67dd4fc9de34e5da529f6434bb6efe`).
- Eliminating stale `0.1.2` and `0.1.3` references across prose and manifests.

## 3.2 Spark Lifecycle & Process Hygiene (~1,600 words)
<!-- Diagram: ../assets/diagrams/fig-03-spark-teardown.svg -->
- Host/guest isolation under `vfkit` and `gvproxy`.
- Zero-lingering-process checks after `wl spark down`.
- Guarding parent seed files during ephemeral guest runs.

## 3.3 The `UNKNOWN` Probe Ledger (~1,900 words)
<!-- Diagram: ../assets/diagrams/fig-03-vsock-probe-gap.svg -->
- Why missing `sparks/*/run/vsock-agent.sock` forces `UNKNOWN` rather than synthetic baselines.
- Recording `virtio_vsock_active_rtt`, `nerdctl_probe_ms`, and `virtio_fs_guest_rtt_ms` in receipts.

## 3.4 Comparing Host Proofs Against Guest Telemetry (~1,300 words)
<!-- Diagram: ../assets/diagrams/fig-03-guest-rtt-matrix.svg -->
- Table contrasting `KNOWN` host/digest checks against uncaptured guest metrics.
- Promotion criteria for moving a row from `UNKNOWN` to `KNOWN`.

## 3.5 Recovery Drills & Checklist Gates (#5–#8) (~1,400 words)
- Stale-socket triage and clean rebuild steps.
- Closing checklist items #5, #6, and #8 while leaving #7 gated on live capture.
