# Telemetry Contracts

## Required distinctions
- **Liveness:** whether a process or execution unit is alive enough to continue.
- **Readiness:** whether it can accept the defined workload now.
- **Health:** a declared assessment with explicit scope and checks; not a universal synonym for readiness.
- **Workload status:** state of a particular operation, separate from process status.

## Event identity and correlation
Define stable event names, schema versions, subject and producer identity, timestamp and clock basis, severity, outcome, and correlation/causation identifiers where applicable. Correlation IDs connect events but do not prove causality. Preserve identity across Node, Spark, runtime, and Crystal boundaries without relying on message text.

## Signal quality
Bound metric-label cardinality; specify units and aggregation windows; document trace sampling; detect missing, duplicated, delayed, malformed, and out-of-order signals. Avoid unbounded high-cardinality metric labels.
