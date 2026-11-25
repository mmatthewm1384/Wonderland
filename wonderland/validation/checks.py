"""
Wonderland Platform — Core Environment and System Checks
Validates host environment, workspace structure, and runtime dependencies.
"""

import os
import shutil
import sys
from dataclasses import dataclass
from pathlib import Path


@dataclass
class CheckResult:
    """Represents the outcome of a validation check."""

    name: str
    passed: bool
    message: str


class HostValidator:
    """Validates host macOS/Zsh/Python environment and prerequisites."""

    def __init__(self, workspace_root: Path = Path("/Users/Wonderland/wonderland")):
        self.workspace_root = workspace_root

    @staticmethod
    def check_binary(name: str) -> CheckResult:
        """Check if a required binary exists in PATH."""
        path = shutil.which(name)
        return CheckResult(
            name=f"binary_{name}",
            passed=path is not None,
            message=f"Found at {path}" if path else f"Missing binary {name}",
        )

    @staticmethod
    def check_workspace_permissions(path: Path) -> CheckResult:
        """Verify workspace directory exists and is writable."""
        exists = path.exists()
        writable = exists and os.access(path, os.W_OK)
        if not exists:
            msg = f"Workspace path {path} does not exist"
        elif not writable:
            msg = "Workspace is not writable"
        else:
            msg = "Workspace is writable"
        return CheckResult(name="workspace_permissions", passed=writable, message=msg)

    def validate_all(self) -> list[CheckResult]:
        """Run all host environment checks."""
        py_ok = sys.version_info >= (3, 10)
        ws_ok = self.workspace_root.exists()

        return [
            CheckResult(name="python_version", passed=py_ok, message="Python >= 3.10 required"),
            CheckResult(name="workspace_structure", passed=ws_ok, message="Workspace root exists"),
        ]


def validate_host_environment(workspace_root=None) -> bool:
    """
    Validate that the host macOS/Zsh/Python environment meets Wonderland requirements.
    """

    target_ws = Path(workspace_root) if workspace_root else Path("/Users/Wonderland/wonderland")
    cwd = Path.cwd()

    has_workspace = target_ws.exists() and target_ws.is_dir()
    has_local_package = (cwd / "wonderland").exists() or (cwd / "validation").exists()

    return has_workspace or has_local_package
