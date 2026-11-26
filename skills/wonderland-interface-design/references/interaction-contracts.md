# Interaction Contracts & State Communication

Every actionable control defines purpose, preconditions, state, outcome, failure behavior, and recovery path. Distinguish idle, loading, success, partial success, warning, blocked/unauthorized, failed, offline, and stale states where relevant. Never communicate success before the operation confirms it. Errors explain what happened, what remains unchanged where known, and a safe next step.

Separate presentation from domain rules, authorization, persistence, and runtime execution. The UI may request an action but must not decide whether it is permitted. Avoid hidden coupling between styling and business behavior. Shared components document inputs, outputs/events, state ownership, and compatibility expectations.
