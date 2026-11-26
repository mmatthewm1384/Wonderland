# Wonderland Architecture Reference

This file is a concise reference for concepts and decision checks used by the `wonderland-architecture` skill. If current repository documentation conflicts with this file, inspect the documented authority hierarchy and resolve the conflict explicitly rather than silently choosing.

## Canonical vocabulary

| Term | Meaning | Do not confuse with |
|---|---|---|
| Crystal | Persistent addressable memory and lineage | A runtime container or disposable workspace |
| Spark | Isolated computation with an independently governed lifecycle | Durable memory |
| Crystal Mesh | Identity, trust, topology, relationship, and authorized-interaction fabric | A mere network connection |
| Node | Host or execution presence | The workload itself |
| Veil | Isolation and security boundary | Authentication alone |
| Evidence | Verifiable result plus provenance | A status label or assertion |
| FORGE | Creation/factory system | Runtime governance |
| ATLAS | Universal discovery/experience surface | The source of all authority |
| AURA | Universal design language | A platform security contract |

PRISM is the defined term for a governed lifecycle-aware artifact unless canonical project sources explicitly establish a newer name or transition. Verify naming changes from source-of-truth documents; do not infer implementation status from terminology.

## Evidence vocabulary

- `PLANNED`: not executed.
- `EXECUTED`: procedure ran; outcome still needs evaluation.
- `PASS`: a specified assertion was observed to hold.
- `FAIL`: a specified assertion was observed to fail.
- `BLOCKED`: procedure could not be completed.
- `CERTIFIED`: the required certification procedure passed and the evidence was recorded.

Evidence records should identify version/revision, inputs, environment, procedure, result, and limitations where relevant. Never manufacture evidence.

## Review checklist

### Architecture
- Is this a platform primitive or a domain-specific implementation?
- Is there already a canonical contract or implementation?
- Are authority and ownership explicit?
- Are interfaces versioned and errors specified?
- Are durable and volatile state clearly separated?
- Can the change be tested, reproduced, and rolled back?

### Security
- What is the threat model and trust boundary?
- Are identity and authorization independently checked?
- Does the operation fail closed?
- Are path traversal, replay, race/TOCTOU, tampering, and resource exhaustion relevant?
- Can untrusted data alter a privileged decision?
- Are secrets excluded from artifacts and logs?

### Lifecycle and persistence
- What happens on timeout, cancellation, crash, host restart, and partial write?
- Is publication atomic or otherwise recoverable?
- Can the durable result be reconstructed without the original compute instance?
- Is teardown verification separate from persistence acceptance?
- Is deletion protected against concurrent reference changes?

### Verification
- Are assertions defined before tests run?
- Are both positive and negative paths tested?
- Are failure results retained?
- Does the evidence prove the actual claim, rather than a weaker proxy?
- Is certification independent enough for the risk?

### Operational readiness
- Are observability and actionable errors available?
- Are resource limits and cleanup bounded?
- Are backup, recovery, and rollback procedures clear?
- Does the change avoid machine-specific paths and hidden environment dependencies?
- Are documentation and implementation status consistent?

## Documentation hierarchy

Wonderland Constitution → Wonderland Operating Standard → Domain Standards / Domain Doctrine → Policies → ADRs → Technical Specifications → Operational Runbooks → Evidence Records → Implementation Guides.

A lower-level implementation detail must not silently redefine a higher-level invariant. Raise conflicts explicitly and propose a governed resolution.

## Response format reference

For architecture reviews and implementation tasks, use these headings when useful:

1.  **Current state** — verified facts, assumptions, unknowns.
2.  **Finding** — the core issue and why it matters.
3.  **Boundaries and risks** — trust, lifecycle, persistence, failure modes.
4.  **Recommendation** — preferred option and trade-offs.
5.  **Implementation** — minimal concrete change or patch.
6.  **Verification** — commands, assertions, and observed results.
7.  **Recovery** — rollback, repair, or reconstruction path.
8.  **Next step** — one actionable step, not an open-ended list.

Keep the answer direct and technically precise. Include executable commands or patches when requested. Do not pad a response with generic advice. Challenge assumptions respectfully when evidence or architectural consistency warrants it.

## Completion criteria reference

A task is not complete merely because code was written. Mark it complete only to the extent supported by evidence:

  - acceptance criteria are explicit;
  - contracts and boundaries are understood;
  - implementation is scoped and reversible;
  - relevant tests were run and results are accurately reported;
  - security and failure cases are addressed in proportion to risk;
  - evidence is recorded or its absence is clearly stated;
  - recovery is possible for meaningful state changes;
  - remaining limitations and the next step are clear.
