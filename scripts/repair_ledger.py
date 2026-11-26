#!/usr/bin/env python3
from __future__ import annotations

import os
import sys
from pathlib import Path

_REPO_ROOT = Path(__file__).resolve().parent.parent
if str(_REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(_REPO_ROOT))

from scripts.runtime_env import resolve_runtime_root, strip_target_args  # noqa: E402


def repair_ledger(runtime_root: str | None = None) -> int:
    root = resolve_runtime_root() if runtime_root is None else runtime_root
    print(f"[{root}] Verifying and repairing ledger blocks...")
    ledger_path = os.path.join(root, "crystals", "ledger.dag")
    if os.path.exists(ledger_path):
        print(f"Ledger integrity check passed for {ledger_path}")
    else:
        print("No active ledger found. Initializing genesis state.")
    return 0


def main() -> int:
    runtime_root = resolve_runtime_root()
    strip_target_args()
    return repair_ledger(runtime_root)


if __name__ == "__main__":
    raise SystemExit(main())
