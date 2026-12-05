#!/usr/bin/env zsh
# Wonderland Shared CLI Helpers (cli/_wcommon.zsh)

_wassert_exact_case() {
  python3 - "$1" << 'PY_CASE_CHECK'
import os
import sys
from pathlib import Path

raw = os.path.expanduser(sys.argv[1])
p = Path(raw) if raw.startswith("/") else (Path.cwd() / raw)
parts = p.parts

cur = Path(parts[0])
for part in parts[1:]:
    if part in ("", "."):
        continue
    if part == "..":
        cur = cur.parent
        continue
    if cur.exists() and cur.is_dir():
        try:
            entries = os.listdir(cur)
        except OSError:
            entries = []
        if part not in entries:
            ci_hits = [e for e in entries if e.lower() == part.lower()]
            if ci_hits:
                sys.stderr.write(
                    f"Case mismatch: requested '{cur / part}', but on-disk path is '{cur / ci_hits[0]}'\n"
                )
                sys.exit(2)
    cur = cur / part
PY_CASE_CHECK
}
