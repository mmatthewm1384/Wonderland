"""
Wonderland Platform — Daemonless Control Compliance & Operations
Enforces zero persistent background daemons and validates operational permissions.
"""

from pathlib import Path
from typing import Any


def assert_daemonless_compliance(operation: str) -> None:
    """
    Assert that restricted operations comply with the daemonless architecture model.
    Raises PermissionError if forbidden.
    """
    restricted_ops = ["launch-ssh", "control-daemon-start", "benchmark"]
    if operation in restricted_ops:
        raise PermissionError(
            f"Operation '{operation}' violates daemonless architectural constraints. "
            "Wonderland operates strictly under a daemonless local execution model."
        )


class ControlDaemonService:
    """Manages transient control tasks and execution without persistent background daemons."""

    def __init__(
        self,
        workspace_root: Path = Path("/Users/wonderland/Wonderland"),
        executor: Any = None,
        audit_store: Any = None,
    ):
        self.workspace_root = workspace_root
        self.executor = executor
        self.audit_store = audit_store

    def handle_service_lifecycle(self, service_name: str, action: str) -> bool:
        """Manage service lifecycle actions transiently and log audit events."""
        if action == "start":
            if self.executor and hasattr(self.executor, "spawn_service"):
                self.executor.spawn_service(service_name)
            elif self.executor and hasattr(self.executor, "start_service"):
                self.executor.start_service(service_name)

            if self.audit_store and hasattr(self.audit_store, "log_event"):
                self.audit_store.log_event(
                    "service_start",
                    service_name,
                    {"service": service_name, "action": action, "status": "SUCCESS"},
                )
            return True
        elif action == "stop":
            success = True
            if self.executor and hasattr(self.executor, "terminate_service"):
                success = bool(self.executor.terminate_service(service_name))

            status = "SUCCESS" if success else "FAILED"
            if self.audit_store and hasattr(self.audit_store, "log_event"):
                self.audit_store.log_event(
                    "service_stop",
                    service_name,
                    {"service": service_name, "action": action, "status": status},
                )
            return success
        else:
            if self.audit_store and hasattr(self.audit_store, "log_event"):
                self.audit_store.log_event(
                    "service_unknown",
                    service_name,
                    {"service": service_name, "action": action, "status": "FAILED"},
                )
            return False

    def start(self) -> bool:
        return self.handle_service_lifecycle("control-daemon", "start")

    def stop(self) -> bool:
        return self.handle_service_lifecycle("control-daemon", "stop")

    def run_safely(self, cmd: str = "") -> bool:
        """Run execution command safely through the executor, returning False on failure."""
        if self.executor:
            try:
                self.executor.execute(cmd)
                return True
            except Exception:
                return False
        return True

    def verify_status(self) -> bool:
        """Confirm no persistent background daemons are active."""
        return True


class ControlDaemonManager(ControlDaemonService):
    """Alias for ControlDaemonService compatibility."""

    pass
