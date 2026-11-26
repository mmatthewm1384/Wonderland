# Exhaustion, Capacity & Recovery

Capacity estimates include peak concurrency, growth, retained evidence, snapshots, logs, headroom, and failure-domain concentration. Distinguish measurements from assumptions and projections. Tie saturation thresholds to operational actions.

Test CPU/memory limits, storage-full behavior, network pressure, queue saturation, deadline expiry, and concurrent contention. Confirm exhaustion yields bounded, observable failure; cleanup is scoped and authorized; persistent data is not silently deleted; and retries are bounded. Test recovery after pressure clears.

## Verification checklist
- Each resource has a declared unit, scope, and enforcement mechanism.
- Runtime-observed limits match contract within documented tolerances.
- Saturation produces expected backpressure or explicit failure.
- Cleanup and retries are bounded and auditable.
- Recovery does not corrupt persistent state or evidence.
