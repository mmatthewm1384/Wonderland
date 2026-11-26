# Principal and Identifier Model

## Principal classes
Model a principal by its role in an interaction, not by its runtime location alone. Typical classes include human operator, service, workload, Spark, Node, device, and external organization. These are modeling categories, not automatic permission grants.

## Identity record
A proposed identity record should contain:
- immutable or stable principal identifier;
- principal class and owning namespace;
- issuer or authoritative registration source;
- lifecycle owner and contact path;
- status and status-change provenance;
- authentication method reference (never the secret);
- trust assertions with issuer, scope, evidence, issue time, expiry, and revocation status.

Avoid embedding mutable display names, hostnames, IP addresses, or filesystem paths as the sole durable identity.

## Required distinctions
- Identification: which principal is being referenced?
- Authentication: what evidence establishes control of the claimed identity?
- Authorization: which action is permitted, under which policy?
- Trust: which assertions from which issuer are accepted, for what scope and period?

A successful answer to one question does not answer the others.

## Lifecycle
Define enrollment, activation, rotation, suspension, revocation, recovery, and retirement. Every transition needs an authorized actor or authority, preconditions, resulting state, timestamp, and evidence reference. Revocation must have a propagation and verification strategy.

## Review questions
1. Can two principals collide across namespaces?
2. Can an identifier be reassigned? If so, how is historical identity preserved?
3. What happens when an issuer is compromised or unavailable?
4. How are dormant and orphaned principals detected?
5. What is the bounded recovery path after credential loss?
