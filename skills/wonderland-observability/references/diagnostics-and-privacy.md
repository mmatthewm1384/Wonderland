# Diagnostics, Redaction & Retention

Redact credentials, tokens, private keys, and unnecessary personal data before persistence or export. Prefer allowlisted fields over broad payload capture. Define access controls, retention, deletion, and incident-preservation rules at the governing layer.

A diagnostic bundle should record subject/version, collection method, time range, environment, redaction status, checks, results, and known gaps. Do not silently omit failed collectors. Distinguish missing telemetry from healthy state. Bound retries, payload sizes, buffering, and storage consumption.

## Verification checklist
- Schema validation rejects missing required fields and invalid types.
- Health-state semantics are tested independently.
- Correlation survives a multi-component operation.
- Secret fixtures do not appear in emitted telemetry.
- Cardinality, retention, and collector-failure behavior are tested.
