# Runtime State & Recovery

Model at least: ABSENT, CONFIGURED, STARTING, READY, EXECUTING, STOPPING, STOPPED, FAILED, and RECOVERY_REQUIRED where applicable. Define allowed transitions for the actual runtime rather than assuming every backend shares identical semantics.

For every transition, specify initiator, preconditions, timeout, observable evidence, failure behavior, and recovery action. Persisted state, logs, and snapshots must have explicit ownership and retention expectations.

A successful start does not prove the workload succeeded; workload success does not prove persistence; persistence does not prove recoverability. Recovery is demonstrated only by an executed, scoped reconstruction or restoration check.
