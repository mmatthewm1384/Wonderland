#!/usr/bin/env python3
"""Read-only inventory and completeness check for Wonderland documentation."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Any, cast

WORKSPACE_ROOT = Path("/Users/wonderland/Wonderland").resolve()
DEFAULT_DOCS_ROOT = WORKSPACE_ROOT / "docs"

LINK_RE = re.compile(r"\[[^\]]+\]\(([^)#\s]+)(?:#[^)]*)?\)")
BACKTICK_DOC_RE = re.compile(r"`((?:docs/|\.github/|README\.md|CONTRIBUTING\.md|CHANGELOG\.md)[^`\s]+\.md)`")
FRONTMATTER_KEY_RE = re.compile(r"^([a-zA-Z0-9_-]+):\s*(.+?)\s*$")
RECOMMENDED_META = ("title", "status", "authority")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def parse_frontmatter_keys(text: str) -> set[str]:
    keys: set[str] = set()
    lines = text.splitlines()
    if lines and lines[0].strip() == "---":
        for line in lines[1:60]:
            if line.strip() == "---":
                break
            m = FRONTMATTER_KEY_RE.match(line)
            if m:
                keys.add(m.group(1).lower())
    # Also accept top-level bullet/key lines if YAML frontmatter is absent
    for line in lines[:40]:
        cleaned = line.lstrip("-*> ").strip()
        m = FRONTMATTER_KEY_RE.match(cleaned)
        if m:
            keys.add(m.group(1).lower())
    return keys


def load_expected_paths(expected_file: Path | None, workspace_root: Path) -> list[Path]:
    if expected_file is None:
        return []
    raw = expected_file.read_text(encoding="utf-8").strip()
    if not raw:
        return []
    entries: list[str]
    if expected_file.suffix == ".json":
        data = json.loads(raw)
        entries = [str(x) for x in data] if isinstance(data, list) else []
    else:
        entries = [
            line.strip()
            for line in raw.splitlines()
            if line.strip() and not line.strip().startswith("#")
        ]
    resolved_list: list[Path] = []
    for item in entries:
        p = Path(item)
        resolved_list.append(p.resolve() if p.is_absolute() else (workspace_root / p).resolve())
    return resolved_list


def collect_markdown_files(docs_root: Path) -> list[Path]:
    return sorted(
        p.resolve()
        for p in docs_root.rglob("*.md")
        if p.is_file() and ".git" not in p.parts
    )


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Read-only check for saved Wonderland documentation files and broken doc links."
    )
    parser.add_argument(
        "--docs-root",
        type=Path,
        default=DEFAULT_DOCS_ROOT,
        help="Documentation directory to inventory (default: /Users/wonderland/Wonderland/docs)",
    )
    parser.add_argument(
        "--workspace-root",
        type=Path,
        default=WORKSPACE_ROOT,
        help="Workspace root directory (default: /Users/wonderland/Wonderland)",
    )
    parser.add_argument(
        "--expected-list",
        type=Path,
        default=None,
        help="Optional file (one relative/abs path per line or JSON array) of expected docs",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Emit machine-readable JSON report to stdout",
    )
    args = parser.parse_args()

    docs_root = args.docs_root.resolve()
    workspace_root = args.workspace_root.resolve()

    if not workspace_root.exists():
        print(f"INCONCLUSIVE: workspace root not found: {workspace_root}", file=sys.stderr)
        return 2

    if not docs_root.exists():
        print(f"FAIL: docs root not found: {docs_root}", file=sys.stderr)
        return 1

    md_files = collect_markdown_files(docs_root)
    md_set = set(md_files)

    empty_docs: list[str] = []
    missing_meta_docs: list[dict[str, object]] = []
    broken_links: list[dict[str, str]] = []
    referenced_docs: set[Path] = set()
    inventory: list[dict[str, object]] = []

    for doc_path in md_files:
        text = doc_path.read_text(encoding="utf-8", errors="replace")
        if not text.strip():
            empty_docs.append(str(doc_path))

        keys = parse_frontmatter_keys(text)
        missing_keys = [k for k in RECOMMENDED_META if k not in keys]
        if missing_keys:
            missing_meta_docs.append({"doc": str(doc_path), "missing": missing_keys})

        # Check Markdown links and backticked workspace .md references
        targets: list[str] = [m.group(1) for m in LINK_RE.finditer(text)]
        targets.extend(m.group(1) for m in BACKTICK_DOC_RE.finditer(text))

        for raw_target in targets:
            if raw_target.startswith(("http://", "https://", "mailto:")):
                continue
            cand = Path(raw_target)
            target_resolved = (
                cand.resolve() if cand.is_absolute() else (doc_path.parent / cand).resolve()
            )
            # Fallback to workspace root for workspace-relative paths like docs/...
            if not target_resolved.exists() and not cand.is_absolute():
                alt = (workspace_root / cand).resolve()
                if alt.exists():
                    target_resolved = alt

            if not target_resolved.exists():
                broken_links.append(
                    {
                        "doc": str(doc_path),
                        "target": raw_target,
                        "resolved": str(target_resolved),
                    }
                )
            elif target_resolved.suffix == ".md":
                referenced_docs.add(target_resolved.resolve())

        inventory.append(
            {
                "path": str(doc_path),
                "bytes": doc_path.stat().st_size,
                "sha256": sha256_file(doc_path),
            }
        )

    expected_paths = load_expected_paths(args.expected_list, workspace_root)
    missing_expected = [str(p) for p in expected_paths if not p.exists()]
    unreferenced_docs = sorted(str(p) for p in (md_set - referenced_docs))

    status = "PASS"
    if missing_expected or broken_links or empty_docs:
        status = "FAIL"

    report = {
        "status": status,
        "workspace_root": str(workspace_root),
        "docs_root": str(docs_root),
        "total_markdown_docs": len(md_files),
        "empty_docs": empty_docs,
        "missing_expected_docs": missing_expected,
        "broken_doc_links": broken_links,
        "missing_recommended_metadata": missing_meta_docs,
        "unreferenced_docs": unreferenced_docs,
        "documents": inventory,
    }

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print(f"STATUS: {status}")
        print(f"Docs scanned ({docs_root}): {len(md_files)}")
        print(f"Empty docs: {len(empty_docs)}")
        for p in empty_docs:
            print(f"  - EMPTY: {p}")
        if args.expected_list is not None:
            print(f"Missing expected docs: {len(missing_expected)}")
            for p in missing_expected:
                print(f"  - MISSING_EXPECTED: {p}")
        print(f"Broken doc references: {len(broken_links)}")
        for item in broken_links:
            print(f"  - BROKEN_REF in {item['doc']}: '{item['target']}' -> {item['resolved']}")
        print(f"Docs missing recommended metadata ({', '.join(RECOMMENDED_META)}): {len(missing_meta_docs)}")
        for item in cast(list[dict[str, Any]], missing_meta_docs):
            print(f"  - META_WARN {item['doc']}: missing {item['missing']}")
        print(f"Unreferenced docs (informational): {len(unreferenced_docs)}")
        for p in unreferenced_docs:
            print(f"  - UNREFERENCED: {p}")

    return 0 if status == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
