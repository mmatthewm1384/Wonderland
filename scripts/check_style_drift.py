#!/usr/bin/env python3
"""Read-only checker for Wonderland documentation provenance, digests, and drift."""

from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path

WORKSPACE_ROOT = Path("/Users/wonderland/Wonderland").resolve()
DEFAULT_DOCS_ROOT = WORKSPACE_ROOT / "docs"

REQUIRED_META_KEYS = ("source:", "source_sha256:", "style:", "status:")
FORBIDDEN_OVERRIDE_MARKERS = ("HAND_OVERRIDE", "BYPASS_STYLE", "TODO_SPEC")
EPISTEMIC_PATTERN = re.compile(r"\[(KNOWN|INFERRED|PROPOSED|UNKNOWN)\]")
META_LINE_RE = re.compile(r"^\s*[-*>]?\s*`?([a-zA-Z0-9_]+):`?\s*(.+?)\s*$")
SHA256_HEX_RE = re.compile(r"^[0-9a-fA-F]{64}$")


def compute_sha256(file_path: Path, chunk_size: int = 1024 * 1024) -> str:
    """Compute lowercase SHA-256 hex digest in read-only streaming chunks."""
    digest = hashlib.sha256()
    with file_path.open("rb") as handle:
        while True:
            chunk = handle.read(chunk_size)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def compute_sha256_excluding_key(file_path: Path, excluded_key: str = "source_sha256") -> str:
    """Compute SHA-256 over lines except excluded_key when a file references itself."""
    digest = hashlib.sha256()
    key_prefix = re.compile(rf"^\s*[-*>]?\s*`?{re.escape(excluded_key)}:`?\b", re.IGNORECASE)
    for line in file_path.read_text(encoding="utf-8").splitlines(keepends=True):
        if key_prefix.match(line):
            continue
        digest.update(line.encode("utf-8"))
    return digest.hexdigest()


def extract_metadata(text: str) -> dict[str, str]:
    """Extract simple key: value header lines from the top of a Markdown file."""
    meta: dict[str, str] = {}
    for line in text.splitlines()[:40]:
        match = META_LINE_RE.match(line)
        if not match:
            continue
        key, raw_val = match.group(1), match.group(2).strip()
        cleaned_val = raw_val.strip("`\"' ")
        if key not in meta:
            meta[key] = cleaned_val
    return meta


def resolve_source_path(raw_source: str, workspace_root: Path) -> Path | None:
    """Resolve a source path inside workspace_root; return None if outside root."""
    candidate = Path(raw_source)
    resolved = candidate.resolve() if candidate.is_absolute() else (workspace_root / candidate).resolve()
    try:
        resolved.relative_to(workspace_root)
    except ValueError:
        return None
    return resolved


def audit_doc(path: Path, workspace_root: Path) -> list[str]:
    text = path.read_text(encoding="utf-8")
    issues: list[str] = []
    meta = extract_metadata(text)

    for key in REQUIRED_META_KEYS:
        if key.rstrip(":") not in meta:
            issues.append(f"{path}: missing metadata key '{key.rstrip(':')}'")

    for marker in FORBIDDEN_OVERRIDE_MARKERS:
        if marker in text:
            issues.append(f"{path}: forbidden override marker '{marker}' found")

    if not EPISTEMIC_PATTERN.search(text):
        issues.append(f"{path}: no epistemic tag ([KNOWN]|[INFERRED]|[PROPOSED]|[UNKNOWN]) found")

    raw_source = meta.get("source", "")
    recorded_hash = meta.get("source_sha256", "").lower()

    if recorded_hash and recorded_hash != "self" and not SHA256_HEX_RE.match(recorded_hash):
        issues.append(f"{path}: invalid source_sha256 format '{recorded_hash}'")

    if raw_source:
        source_path = resolve_source_path(raw_source, workspace_root)
        if source_path is None:
            issues.append(f"{path}: source path '{raw_source}' escapes workspace root '{workspace_root}'")
        elif not source_path.exists():
            issues.append(f"{path}: canonical source file not found '{source_path}'")
        elif not source_path.is_file():
            issues.append(f"{path}: canonical source path is not a regular file '{source_path}'")
        elif recorded_hash == "self":
            if source_path != path.resolve():
                issues.append(f"{path}: 'source_sha256: self' requires source to resolve to self")
        elif recorded_hash:
            is_self_source = source_path == path.resolve()
            is_mutable_notes = (
                meta.get("authority", "").lower() == "notes"
                or meta.get("mutable", "").lower() in {"true", "yes", "1"}
            )
            if not (is_self_source and is_mutable_notes):
                actual_hash = (
                    compute_sha256_excluding_key(source_path, "source_sha256")
                    if is_self_source
                    else compute_sha256(source_path)
                )
                if actual_hash != recorded_hash:
                    issues.append(
                        f"{path}: SHA-256 mismatch for '{source_path}' "
                        f"(recorded={recorded_hash}, actual={actual_hash})"
                    )

    return issues


def main() -> int:
    docs_root = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else DEFAULT_DOCS_ROOT
    workspace_root = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 else WORKSPACE_ROOT

    if not docs_root.exists():
        print(f"Docs path not found: {docs_root}", file=sys.stderr)
        return 2
    if not workspace_root.exists():
        print(f"Workspace path not found: {workspace_root}", file=sys.stderr)
        return 2

    md_files = sorted(docs_root.rglob("*.md"))
    failures: list[str] = []
    for doc in md_files:
        failures.extend(audit_doc(doc, workspace_root))

    if failures:
        for item in failures:
            print(item)
        return 1

    print(
        f"OK: audited {len(md_files)} markdown files under {docs_root} "
        f"against {workspace_root} with zero drift or digest mismatches."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
