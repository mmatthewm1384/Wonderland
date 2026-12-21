from pathlib import Path

from wonderland.validation.checks import CheckResult, HostValidator


def _check_podman_socket(sock_path: Path) -> CheckResult:
    if sock_path.exists():
        return CheckResult(name="podman_socket", passed=True, message=f"Found Podman socket: {sock_path}")
    return CheckResult(
        name="podman_socket",
        passed=False,
        message=f"Podman socket not found: {sock_path}",
    )


class ValidationSuite:
    def __init__(self, workspace_root: Path | str = "/Users/wonderland/Wonderland") -> None:
        self.workspace_root = Path(workspace_root)
        self.results: list[CheckResult] = []

    def run_all(self) -> bool:
        """Execute all host environment and platform pre-flight checks."""
        self.results.clear()

        # 1. Binary checks
        for binary in ["vfkit", "podman", "python3", "git", "ruff"]:
            self.results.append(HostValidator.check_binary(binary))

        # 2. Workspace writability
        self.results.append(HostValidator.check_workspace_permissions(self.workspace_root))

        # 3. Podman socket check (infer from standard user runtime dir or machine path)
        podman_sock = Path.home() / ".local/share/containers/podman/machine/qemu/podman.sock"
        self.results.append(_check_podman_socket(podman_sock))

        # Return True if all checks passed
        return all(r.passed for r in self.results)
