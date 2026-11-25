"""
Wonderland Control Plane — Daemonless Architectural Enforcement
"""

RESTRICTED_OPERATIONS = {"launch-ssh", "control-daemon-start", "benchmark"}


def assert_daemonless_compliance(operation: str) -> None:
    """
    Enforce daemonless architecture contracts by blocking persistent daemons,
    unauthorized SSH spawning, and disallowed benchmarks.
    Raises PermissionError if the operation violates the architecture model.
    """
    if operation in RESTRICTED_OPERATIONS:
        raise PermissionError(
            f"Operation '{operation}' violates the daemonless architectural contract."
        )
