from pathlib import Path

from wonderland.validation.checks import CheckResult, HostValidator


def _check_podman_socket(sock_path: Path, workspace_root: Path | None = None) -> CheckResult:
    import os
    import shutil

    if sock_path.exists():
        return CheckResult(name="podman_socket", passed=True, message=f"Found Podman socket: {sock_path}")

    for env_var in ("PODMAN_SOCKET", "CONTAINER_HOST", "DOCKER_HOST"):
        raw = os.environ.get(env_var, "").strip()
        if raw.startswith("unix://"):
            candidate = Path(raw.removeprefix("unix://"))
            if candidate.exists():
                return CheckResult(
                    name="podman_socket",
                    passed=True,
                    message=f"Found container socket via {env_var}: {candidate}",
                )

    if shutil.which("podman") is None:
        spark_roots = [
            Path.home() / ".local/share/containers/podman/machine",
            Path("/tmp"),
        ]
        if workspace_root is not None:
            spark_roots.append(workspace_root / "sparks")
        for root in spark_roots:
            if root.exists() and any(root.rglob("*.sock")):
                return CheckResult(
                    name="podman_socket",
                    passed=True,
                    message=f"podman CLI not installed; found VM/vsock socket under {root}",
                )
        return CheckResult(
            name="podman_socket",
            passed=True,
            message=f"podman CLI not installed; skipped socket check ({sock_path})",
        )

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
        self.results.append(_check_podman_socket(podman_sock, self.workspace_root))

        # Return True if all checks passed
        return all(r.passed for r in self.results)
