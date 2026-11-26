# Operations & Recovery Reference

## Runbook structure
1. Purpose and scope
2. Target identity and impact boundary
3. Required authority and permissions
4. Preconditions and dependency checks
5. Baseline capture
6. Ordered procedure with expected result per step
7. Stop conditions and escalation
8. Rollback or recovery procedure
9. Post-operation verification
10. Evidence and completion record

## Recovery concepts
- **RTO:** target time to restore an agreed service level.
- **RPO:** target maximum tolerable data loss, expressed as time or an agreed state boundary.
- **Rollback:** return to a known prior configuration or version; it may not reverse external side effects.
- **Restore:** reconstruct state from retained backup or snapshot material.
- **Replay:** reapply a defined sequence of recorded events or operations.
- **Recovery verification:** checks that prove the restored system meets declared acceptance criteria.

## Incident safeguards
- Preserve timestamps, logs, configuration identity, and relevant evidence.
- Avoid destructive cleanup before diagnostics are captured when safe.
- Use bounded retries; determine whether the operation is idempotent before retrying.
- Keep secrets out of incident notes and command output.
- Separate containment, restoration, and root-cause analysis.
- Record manual deviations from the runbook.

## Recovery drill evidence
Record the tested failure scenario, starting state, restore source, procedure/version, elapsed time where measured, observed data loss where measured, integrity checks, service checks, deviations, and unresolved gaps. Never invent RTO/RPO measurements or claim a drill occurred without execution evidence.
