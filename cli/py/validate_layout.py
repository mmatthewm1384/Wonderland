#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REQUIRED_DIRS = [
    "adr",
    "cli/py",
    "crates",
    "guest/wl-vsock-agent",
    "images/golden-debian",
    "mesh/wireguard",
    "mesh/zones",
    "apps/macos",
    "apps/ios",
    "apps/shared",
    "docs/architecture",
    "docs/runbooks",
    "skills",
]

CANONICAL_LANES = [
    "[PIN] Wonderland — Crystal & Spark Alignment",
    "[PIN] Wonderland — Golden & Runtime",
    "[PIN] Wonderland — Apple Apps (iOS, macOS & Cross-Platform / Xcode)",
    "[PIN] Wonderland — Channel Alignment & .zshrc Architecture",
    "[PIN] Wonderland — CLI Tooling & Zsh",
    "[PIN] Wonderland — FORGE & PRISM",
    "[PIN] Wonderland — Audio & DSP Research",
    "[PIN] Wonderland — Crystal Mesh",
    "[PIN] Wonderland — Governance & Docs",
]

EPISTEMIC_RE = re.compile(r"\b(KNOWN|INFERRED|PROPOSED|UNKNOWN)\b")
GEODE_RE = re.compile(r"\bGeode\b")
UBUNTU_RE = re.compile(r"\bUbuntu\b", re.IGNORECASE)
SPARK_SCOPE_RE = re.compile(r"\b(spark|golden-debian|golden_debian)\b", re.IGNORECASE)
SPACED_HASH_RE = re.compile(r"(?m)(?<!^)(?<!#)(?<!\w)#\s+[A-Za-z0-9_-]+")


def _is_spark_or_golden_doc(rel: str, text: str) -> bool:
    rel_lower = rel.lower()
    if "golden-debian" in rel_lower or "golden_debian" in rel_lower or "spark" in rel_lower:
        return True
    return bool(SPARK_SCOPE_RE.search(text))


def validate_root(root: Path) -> dict:
    findings = []
    missing_dirs = [rel for rel in REQUIRED_DIRS if not (root / rel).is_dir()]
    for rel in missing_dirs:
        findings.append({"level": "ERROR", "code": "MISSING_DIR", "path": rel})

    if not (root / ".gitignore").is_file():
        findings.append({"level": "ERROR", "code": "MISSING_GITIGNORE", "path": ".gitignore"})

    doc_files = []
    for sub in ("adr", "docs"):
        base = root / sub
        if base.is_dir():
            doc_files.extend(sorted(base.rglob("*.md")))

    lane_hits = set()
    for path in doc_files:
        rel = str(path.relative_to(root))
        text = path.read_text(encoding="utf-8", errors="replace")
        for lane in CANONICAL_LANES:
            if lane in text:
                lane_hits.add(lane)
        if GEODE_RE.search(text):
            findings.append({"level": "ERROR", "code": "BANNED_TERM_GEODE", "path": rel})
        if _is_spark_or_golden_doc(rel, text) and UBUNTU_RE.search(text):
            findings.append({"level": "ERROR", "code": "BANNED_TERM_UBUNTU_IN_SPARK_DOC", "path": rel})
        if SPACED_HASH_RE.search(text):
            findings.append({"level": "WARN", "code": "SPACED_HASH_TOKEN", "path": rel})
        if not EPISTEMIC_RE.search(text):
            findings.append({"level": "WARN", "code": "MISSING_EPISTEMIC_TAG", "path": rel})

    errors = [f for f in findings if f["level"] == "ERROR"]
    return {
        "root": str(root),
        "ok": len(errors) == 0,
        "docs_scanned": len(doc_files),
        "canonical_lanes_referenced": sorted(lane_hits),
        "missing_dirs": missing_dirs,
        "findings": findings,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default="/Users/wonderland/Wonderland")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    report = validate_root(Path(args.root))
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print(f"[validate_layout] ok={report['ok']} docs={report['docs_scanned']} missing={len(report['missing_dirs'])}")
        for f in report["findings"]:
            print(f"[{f['level']}] {f['code']} {f['path']}")
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
