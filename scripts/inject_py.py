from __future__ import annotations

import argparse
import py_compile
import sys
import tempfile
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser(description="Inject Python code by line range or marker.")
    parser.add_argument("--file", required=True, help="Target Python file path")
    parser.add_argument("--start", type=int, help="1-indexed inclusive start line")
    parser.add_argument("--end", type=int, help="1-indexed inclusive end line")
    parser.add_argument("--marker", help="Marker name using '# >>> <NAME>' and '# <<< <NAME>'")
    parser.add_argument("--code-file", required=True, help="Path to replacement Python snippet")
    args = parser.parse_args()

    target = Path(args.file)
    if not target.exists():
        print(f"Target file not found: {target}", file=sys.stderr)
        return 1

    patch_text = Path(args.code_file).read_text(encoding="utf-8")
    if not patch_text.endswith("\n"):
        patch_text += "\n"

    lines = target.read_text(encoding="utf-8").splitlines(keepends=True)

    if args.marker:
        begin_tok = f"# >>> {args.marker}"
        end_tok = f"# <<< {args.marker}"
        b_idx = next((i for i, line in enumerate(lines) if begin_tok in line), None)
        e_idx = next((i for i, line in enumerate(lines) if end_tok in line), None)
        if b_idx is None or e_idx is None or e_idx <= b_idx:
            print(f"Marker pair not found: {begin_tok} .. {end_tok}", file=sys.stderr)
            return 1
        updated = "".join(lines[: b_idx + 1]) + patch_text + "".join(lines[e_idx:])
    else:
        if args.start is None or args.end is None or args.start < 1 or args.end < args.start:
            print("Provide valid --start and --end (1-indexed inclusive) or --marker.", file=sys.stderr)
            return 1
        updated = "".join(lines[: args.start - 1]) + patch_text + "".join(lines[args.end:])

    with tempfile.NamedTemporaryFile("w", suffix=".py", delete=False, encoding="utf-8") as tmp:
        tmp.write(updated)
        tmp_path = Path(tmp.name)

    try:
        py_compile.compile(str(tmp_path), doraise=True)
    except py_compile.PyCompileError as exc:
        tmp_path.unlink(missing_ok=True)
        print(f"Syntax check failed; target untouched: {exc}", file=sys.stderr)
        return 1

    tmp_path.unlink(missing_ok=True)
    target.write_text(updated, encoding="utf-8")
    print(f"Patched and syntax-verified: {target}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
