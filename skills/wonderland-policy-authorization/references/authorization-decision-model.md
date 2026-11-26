# Authorization Decision Model

## Decision tuple
Model a decision using subject, action, object/resource, context, applicable policy/version, decision authority, and decision result. Include reason codes and evidence references where permitted.

## Decision outcomes
Represent allow, deny, and indeterminate separately. Indeterminate is not allow. A policy conflict or unavailable decision authority must not be silently converted into permission.

## Policy traceability
For each control, identify the exact authoritative source, clause or requirement, version, enforcement point, and verification method. If the source is draft or proposed, label it accordingly and do not treat it as enforceable authority.

## Least privilege
Evaluate scope, duration, environment, data classification, and action granularity. Avoid broad wildcard grants. Separate read, write, execute, administer, delegate, and approve capabilities.

## Audit
Record decision timestamp, policy version, principal and resource identifiers, action, outcome, and reason code. Avoid recording secret values or unnecessary personal data.
