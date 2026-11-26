# Migration, Rollback & Post-Change Verification

Document preconditions, source/target versions, ordering, idempotency, compatibility window, data transformation, checkpoints, interruption behavior, and success criteria. Prefer staged, reversible transitions. For non-reversible actions, define compensating actions and residual risk; do not label compensation rollback.

Rollback criteria must be observable and time-bounded where relevant. Preserve pre-change baseline and evidence. After change, independently verify expected state, invariants, telemetry, permissions, compatibility, and recovery. A successful command exit alone is insufficient.

## Verification checklist
- Baseline and target have stable version/digest identifiers.
- Required authorization is recorded separately from implementation.
- Migration interruption and rerun behavior are tested.
- Rollback or compensation is rehearsed where feasible.
- Post-change evidence records PASS/FAIL and unresolved deviations.
