# Runtime Lifecycle Runbook Template

## Target
Runtime/backend/version, host and guest architecture, profile, target workload, configuration identity, and authorized scope.

## Preconditions
Current status, required dependencies, permissions, resource availability, backups/snapshots, and recovery route.

## Procedure
For each step record the exact command/action, timeout, expected output/state, failure signal, and safe next action. Avoid combining unrelated changes.

## Verification
Check process state, readiness/health, workload result, exit code, resource limits, persistence behavior, and shutdown separately as relevant.

## Recovery and closure
Document rollback/reconstruction steps, evidence preservation, cleanup, final observed state, and unresolved risks. Do not perform destructive cleanup until preservation and authorization requirements are satisfied.
