# Bronze Tier — Crystal & Spark `#update` Drafts

- **Status:** IN-FLIGHT / EPHEMERAL
- **Scope:** Scoped `#update` working notes for active alignment changes.

## Active Drafts
- **Payload Framing Contract:** `PROPOSED` — define size limits, timeout handling, and checksum verification for `wl-vsock-agent` request/response envelopes.
- **Gem Promotion Gate:** `PROPOSED` — capture validation steps required before promoting a `Spark` output artifact into durable `Crystal` storage.

## `virtio-vsock` Envelope Contract (`PROPOSED`)
- **Transport:** `AF_VSOCK`, port `1024` between host (planned/unscaffolded `wonderland-spark`; `crates/` is currently empty) and active guest (`guest/wl-vsock-agent`).
- **Framing:** Newline-delimited JSON envelope (`read_until(b'\n')` up to `MAX_LINE_BYTES` = `65536` in `guest/wl-vsock-agent/src/main.rs`).
- **Required Header Fields:** `schema_version` (`"1.0"`), `run_id` (string), `kind` (`"request"` | `"response"` | `"error"`), `sha256` (lowercase hex digest of serialized `payload`), and `payload` (object).
- **Bounds & Timeouts:** Max frame size `64 KiB` (`65536` bytes, matching `guest/wl-vsock-agent/src/main.rs`); default read/write timeout `5s` (clamped to `60s` max in agent). Reject oversized, truncated, malformed, or digest-mismatched frames before execution.
- **Failure & Cleanup:** Return `kind: "error"` with a non-empty `error_code` on rejection; never mutate durable `Crystal` state from an unverified envelope.
- **Verification Status:** `UNKNOWN` — live host ↔ guest round-trip framing and timeout behavior not yet verified in this baseline.
