# Federation, Discovery and Partition Handling

## Federation contract
A federation relationship must state participating domains, responsible authorities, shared identifiers, accepted assertions, allowed interaction scope, data boundaries, revocation behavior, and termination procedure.

Federation does not merge governance domains or create blanket trust.

## Discovery
Discovery results are observations with provenance and freshness. Record source, timestamp, query scope, confidence, and expiry. Distinguish unknown, unreachable, absent, suspended, and decommissioned.

## Routing and interaction
Describe intended paths and required policy checks. Do not generate or apply routing, firewall, DNS, service-mesh, or tunnel changes unless a separate authorized implementation task explicitly permits it.

## Partition behavior
Define safe behavior for network partition, stale membership, conflicting topology observations, and delayed revocation. Prefer bounded degradation over silent widening of access. Specify reconciliation authority and evidence.

## Handoff
Topology proposals hand off to identity/trust, policy/authorization, security, and runtime owners for their respective decisions. No topology document grants access.
