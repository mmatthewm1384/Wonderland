# Mesh Topology and Relationship Model

## Modeling principles
Represent Wonderland as an explicit graph. Nodes represent identified entities or endpoints; edges represent typed relationships. Do not use an undifferentiated line to mean network reachability, ownership, trust, authorization, replication, or dependency.

## Edge record
Each relationship should identify:
- source and target principal/entity IDs;
- relationship type and direction;
- scope and permitted interaction class;
- establishing authority or source;
- creation and review timestamps;
- lifecycle status and expiry/revocation condition;
- evidence and confidence.

## Crystal Mesh
The Mesh connects and governs Crystals and Sparks through identity, trust, topology, relationships, and authorized interaction. It is not merely a network overlay. A network path can exist while a governed interaction remains prohibited.

## Topology views
Keep logical topology, physical placement, network connectivity, trust relationships, and data-flow views distinct but cross-referenceable. Record the source and freshness of each view.

## Validation questions
- Are all endpoints uniquely identified?
- Are edges typed and bounded?
- Are transitive relationships explicitly justified?
- Are ownership, control, and trust boundaries visible?
- Can stale or partitioned nodes be detected without assuming absence means deletion?
