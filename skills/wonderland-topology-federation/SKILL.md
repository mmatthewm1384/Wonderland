---
name: wonderland-topology-federation
description: "Topology, Federation & Mesh Governance. Apply Wonderland's governance contracts to this domain without claiming unauthorized approval, validation, or certification."
---

# Skill 22: Topology, Federation & Mesh Governance

## Purpose

Model how Wonderland Crystals, Sparks, Nodes, services, and external domains are related and permitted to interact, while preserving explicit trust, routing, and governance boundaries.

## Activation

Use when defining or reviewing Crystal Mesh topology, node membership, service relationships, federation boundaries, discovery, routing, or cross-domain interaction.

## Authority boundary

This skill is advisory and operationally bounded. It does not create policy, grant authority, approve changes, execute mutations, or certify outcomes. Follow the applicable authoritative Wonderland sources. If authority or source status is unclear, stop at analysis and report UNKNOWN.

## Scope

  - Logical and physical topology modeling
  - Crystal Mesh relationship and membership modeling
  - Federation boundaries and external-domain relationships
  - Discovery and routing intent
  - Connectivity versus trust and authorization distinctions
  - Partition, degradation, and topology-change analysis

## Exclusions

  - Creating network routes, firewall rules, tunnels, or memberships without authorized implementation
  - Treating reachability as trust or permission
  - Inferring topology from names or stale diagrams
  - Making external parties members of Wonderland by default
  - Changing Veil boundaries or isolation controls without authorization

## Dependencies

  - Wonderland Shared Skill Contract reference in `references/shared-skill-contract.md` (working reference only).
  - Relevant authoritative policies, standards, ADRs, specifications, runbooks, registries, and evidence sources supplied for the task.
  - Domain references in this package. These explain method; they do not supersede authority.

## Required inputs

  - Current topology inventory and source timestamps
  - Node, Crystal, Spark, and service identifiers
  - Trust and authorization references
  - Network and isolation constraints
  - Proposed relationship or topology change

## Expected outputs

  - Topology model with provenance
  - Relationship and membership register
  - Federation boundary assessment
  - Connectivity and failure-domain map
  - Unresolved edges, assumptions, and validation plan

## Procedure

1.  **Establish authority.** Identify the canonical sources, their versions, status, owners, and precedence. Do not treat drafts as approved.
2.  **Inventory current state.** Prefer read-only discovery. Record source, timestamp, scope, and confidence for each observation.
3.  **Define the boundary.** Separate in-scope entities, actions, relationships, and environments from exclusions.
4.  **Analyze.** Apply the relevant reference model. Distinguish KNOWN, INFERRED, PROPOSED, and UNKNOWN.
5.  **Preserve state distinctions.** Report definition, approval, implementation, validation, lifecycle, and certification independently. Do not infer one from another.
6.  **Specify controlled action.** If change is needed, provide a proposal with authority, preconditions, blast radius, reversibility, rollback, and required approvals. Do not execute unless explicitly authorized in the task and permitted by governing sources.
7.  **Verify.** Apply the validation criteria below. Record PASS, FAIL, or UNKNOWN with evidence; never claim checks that were not run.
8.  **Handoff.** Identify required decision owners, unresolved questions, and evidence references.

## Validation criteria

  - Every node and edge has a stable identifier and source
  - Edges declare relationship type, direction, scope, and lifecycle
  - Trust and authorization are not inferred from connectivity
  - Veil boundaries and isolation assumptions are visible
  - Partition and stale-discovery behavior are documented

## Evidence expectations

  - Cite canonical source identifiers, versions, and exact locations where available.
  - Preserve timestamps, digests, tool versions, and execution context for tests or changes.
  - Redact secrets and unnecessary personal data.
  - Separate planned checks from executed checks; include raw result references when available.
  - A PASS is limited to the stated criterion, scope, version, and environment.

## Failure handling

Stop when authority is missing, source identity is ambiguous, a security boundary would be crossed, or evidence conflicts materially. Do not fill gaps with assumptions. Preserve the observed state, report the blocker, and propose the smallest safe next step.

## Status vocabulary

  - **KNOWN:** directly supported by available evidence.
  - **INFERRED:** reasoned conclusion, clearly identified.
  - **PROPOSED:** recommendation or draft requiring applicable review.
  - **UNKNOWN:** insufficient or conflicting evidence.
  - **PASS / FAIL / UNKNOWN:** validation outcome for a defined criterion only.

## References

  - `references/shared-skill-contract.md`
  - `references/mesh-topology-and-relationship-model.md`
  - `references/federation-discovery-and-partition-handling.md`

## Package status

**PROPOSED DRAFT.** Package creation and structural validation do not constitute Wonderland approval, implementation, domain validation, lifecycle activation, or certification.
