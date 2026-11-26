# Compatibility & Adapters

Adapters should translate between explicit contracts and preserve meaning. Document any lossy conversion, defaulting, ordering differences, error mapping, retry behavior, and lifecycle mismatch. Reject incompatible configurations clearly rather than silently approximating required semantics.

A compatibility matrix should identify provider/module version, consumer version, required capabilities, tested combinations, result, limitations, and evidence reference. Do not label a combination compatible merely because it starts successfully; test the required contract behavior.
