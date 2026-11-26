#!/usr/bin/env python3
from __future__ import annotations

import os
import sys

DEFAULT_RUNTIME_CANDIDATES = [
    "/Volumes/WonderlandRuntime",
    "/Volumes/T7_VAULT_HOT",
]


def resolve_runtime_root(
    argv: list[str] | None = None,
    env: os._Environ[str] | dict[str, str] | None = None,
    candidates: list[str] | None = None,
) -> str:
    args = sys.argv if argv is None else argv
    environ = os.environ if env is None else env
    paths = DEFAULT_RUNTIME_CANDIDATES if candidates is None else candidates

    for i, arg in enumerate(args):
        if arg in ("--target", "-t") and i + 1 < len(args):
            return args[i + 1]

    env_root = environ.get("WONDERLAND_RUNTIME_ROOT")
    if env_root:
        return env_root

    for path in paths:
        if os.path.ismount(path) or os.path.exists(os.path.join(path, "disk.img")):
            return path

    return paths[0]


def strip_target_args(argv: list[str] | None = None) -> list[str]:
    args = sys.argv if argv is None else argv
    indices_to_remove: list[int] = []

    for i, arg in enumerate(args):
        if arg in ("--target", "-t") and i + 1 < len(args):
            indices_to_remove.extend([i, i + 1])

    for idx in sorted(set(indices_to_remove), reverse=True):
        args.pop(idx)

    return args
