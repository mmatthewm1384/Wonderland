# Resource Budgets & Allocation

Specify units, scope, enforcement point, default, hard/soft limit, burst behavior, reservation, accounting window, and owner for each budget. Cover CPU, memory, storage, network bandwidth/connections, process/thread counts, and execution duration where relevant. State whether a limit is advisory, monitored, or enforced by the substrate.

Define allocation priority and fairness explicitly. Prevent noisy-neighbor effects through enforceable isolation where available. Prefer backpressure over unbounded queues, uncontrolled retries, or hidden work accumulation. Resource allocation must not depend on undocumented host defaults.
