#!/usr/bin/env python3
"""Idempotent, atomic text/setting injector without shell=True."""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import tempfile
from pathlib import Path


def inject_line_setting(target: Path, prefix: str, new_line: str) -> bool:
    """Replace line starting with `prefix` if present, or append `new_line`."""
    if not target.is_file():
        raise FileNotFoundError(f"Target file not found: {target}")

    original = target.read_text(encoding="utf-8")
    lines = original.splitlines(keepends=True)
    replaced = False
    out_lines: list[str] = []

    for line in lines:
        if line.lstrip().startswith(prefix) and not replaced:
            indent = line[: len(line) - len(line.lstrip())]
            ending = "\n" if line.endswith("\n") else ""
            out_lines.append(f"{indent}{new_line.lstrip()}{ending}")
            replaced = True
        else:
            out_lines.append(line)

    if not replaced:
        if out_lines and not out_lines[-1].endswith("\n"):
            out_lines[-1] += "\n"
        out_lines.append(f"{new_line.rstrip()}\n")

    updated = "".join(out_lines)
    if updated == original:
        return False

    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", dir=str(target.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(updated)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_name, target)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise

    return True


def run_cmd(args: list[str]) -> int:
    proc = subprocess.run(args, shell=False, check=False)
    return proc.returncode


def main() -> int:
    parser = argparse.ArgumentParser(description="Safely inject/update a setting in a target file.")
    parser.add_argument("--file", required=True, type=Path, help="Target file to update atomically")
    parser.add_argument("--prefix", required=True, help="Line prefix to replace in-place if matched")
    parser.add_argument("--line", required=True, help="Replacement or appended line content")
    parser.add_argument("--run-xcodegen", action="store_true", help="Run xcodegen generate after update")
    args = parser.parse_args()

    changed = inject_line_setting(args.file.resolve(), args.prefix, args.line)
    print(f"{'UPDATED' if changed else 'UNCHANGED'}: {args.file.resolve()}")

    if args.run_xcodegen:
        spec_dir = args.file.resolve().parent
        rc = run_cmd([
            "/opt/homebrew/bin/xcodegen",
            "generate",
            "--spec",
            str(spec_dir / "project.yml"),
            "--project",
            str(spec_dir),
        ])
        if rc != 0:
            return rc

    return 0


if __name__ == "__main__":
    sys.exit(main())
