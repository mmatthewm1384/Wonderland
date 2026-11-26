# Automation Contract

For each automation define: identifier/version; purpose; owner; inputs and types; defaults; outputs; preconditions; permissions; dependencies; side effects; idempotency guarantees; timeout/retry policy; exit codes; logging; failure semantics; rollback/recovery; verification; and evidence location.

## Safety gates
Validate inputs before mutation. Prefer dry-run. Resolve paths from the canonical root contract. Bound file/resource scope. Avoid silent overwrite and destructive cleanup. Stop on failed preconditions. Make retries safe and bounded.

## Suggested exit semantics
0 = requested operation and postcondition checks succeeded; nonzero = failure or unmet postcondition. Document specific codes when more detail is useful. Never return success if a required verification failed.
