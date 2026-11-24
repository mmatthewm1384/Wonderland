from __future__ import annotations

import hashlib
import shutil
import subprocess
from pathlib import Path

from wonderland.sparks.config import SparkConfig


def compute_sha256(path: Path) -> str:
    hasher = hashlib.sha256()
    with open(path, "rb") as handle:
        while chunk := handle.read(1024 * 1024):
            hasher.update(chunk)
    return hasher.hexdigest()


class SparkRootFSBuilder:
    def __init__(self, config: SparkConfig) -> None:
        self.config = config

    def verify_golden_baseline(self) -> str:
        golden = self.config.golden_rootfs_path.resolve()
        if not golden.is_file():
            raise FileNotFoundError(f"Golden Debian rootfs not found: {golden}")
        actual = compute_sha256(golden)
        if actual != self.config.golden_rootfs_sha256:
            raise ValueError(
                f"Golden Debian SHA-256 mismatch: expected {self.config.golden_rootfs_sha256}, got {actual}"
            )
        return actual

    def build(self) -> Path:
        golden = self.config.golden_rootfs_path.resolve()
        target = self.config.resolved_disk_path().resolve()
        if target == golden:
            raise ValueError("Refusing to overwrite immutable golden rootfs image")
        self.verify_golden_baseline()
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists():
            target.unlink()
        if subprocess.run(["cp", "-c", str(golden), str(target)], capture_output=True).returncode != 0:
            shutil.copyfile(golden, target)
        return target
