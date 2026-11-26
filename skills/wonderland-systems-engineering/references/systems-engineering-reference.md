# Systems Engineering Reference

## Design review checklist
- Is the problem statement bounded and the desired outcome observable?
- Are requirements and constraints individually identifiable?
- Does each component have a clear responsibility and owner?
- Are interfaces, schemas, error behavior, and compatibility expectations explicit?
- Are data ownership, persistence, identity, and lifecycle responsibilities clear?
- Are security and trust boundaries visible in the design?
- Are dependencies directional and free of avoidable cycles?
- Are partial failure, restart, rollback, and recovery considered?
- Does each critical requirement map to a test, inspection, or other verification method?
- Are assumptions, unknowns, and decisions requiring approval visible?

## Suggested traceability record
`requirement_id → source → design element → acceptance criterion → verification method → evidence reference`

## Trade-off record
For each serious alternative, record: option, benefits, costs, failure modes, reversibility, operational burden, security implications, and rationale for the recommendation.

## Interface contract fields
Identity and version; purpose; caller/callee responsibilities; input schema; output schema; error model; authorization assumptions; side effects; compatibility policy; verification criteria.

## Failure analysis prompts
What if a dependency is absent, slow, stale, corrupted, unauthorized, or returns partial data? What if execution stops between preparation and publication? What can be retried safely? What evidence survives failure?
