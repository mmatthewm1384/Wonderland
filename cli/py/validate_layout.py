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

ALLOWED_STATUSES = {"KNOWN", "INFERRED", "PROPOSED", "UNKNOWN"}
REQUIRED_NODE_KEYS = {"node_id", "role", "status", "wireguard_pubkey"}

EPISTEMIC_RE = re.compile(r"\b(KNOWN|INFERRED|PROPOSED|UNKNOWN)\b")
GEODE_RE = re.compile(r"\bGeode\b")
UBUNTU_RE = re.compile(r"\bUbuntu\b", re.IGNORECASE)
SPARK_SCOPE_RE = re.compile(r"\b(spark|golden-debian|golden_debian)\b", re.IGNORECASE)
SPACED_HASH_RE = re.compile(r"(?m)(?<!^)(?<!#)(?<!\w)#\s+[A-Za-z0-9_-]+")

ADR_FIELD_PATTERNS = {
    "STATUS": re.compile(
        r"(?mi)^[ \t]*(?:#{1,6}\s+.*?\bstatus\b|[-*]\s+)?\*{0,2}(?:adr[ _-]?)?status\*{0,2}\s*:",
    ),
    "DATE": re.compile(
        r"(?mi)^[ \t]*(?:#{1,6}\s+.*?\b(?:date|decided)\b|[-*]\s+)?\*{0,2}(?:effective[ _-]?)?date\*{0,2}\s*:",
    ),
    "VERIFICATION": re.compile(
        r"(?mi)^[ \t]*(?:#{1,6}\s+.*?\b(?:verification|verify|validation|test(?:ing)?\s+plan)\b|[-*]\s*\*{0,2}(?:verification|validation)\*{0,2}\s*:)",
    ),
    "ROLLBACK": re.compile(
        r"(?mi)^[ \t]*(?:#{1,6}\s+.*?\b(?:rollback|revert|backout|recovery)\b|[-*]\s*\*{0,2}(?:rollback|revert)\*{0,2}\s*:)",
    ),
}


def _is_spark_or_golden_doc(rel: str, text: str) -> bool:
    rel_lower = rel.lower()
    if "golden-debian" in rel_lower or "golden_debian" in rel_lower or "spark" in rel_lower:
        return True
    return bool(SPARK_SCOPE_RE.search(text))


def validate_personal_zone_manifest(root: Path) -> list[dict]:
    manifest_path = root / "mesh" / "zones" / "personal.json"
    rel = "mesh/zones/personal.json"
    findings: list[dict] = []

    if not manifest_path.is_file():
        return [{"level": "ERROR", "code": "MISSING_ZONE_MANIFEST", "path": rel}]

    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [{"level": "ERROR", "code": "INVALID_ZONE_JSON", "path": f"{rel}: {exc}"}]

    if not isinstance(data, dict):
        return [{"level": "ERROR", "code": "INVALID_ZONE_ROOT", "path": rel}]

    if data.get("schema_version") != "1.0":
        findings.append({"level": "ERROR", "code": "ZONE_SCHEMA_VERSION", "path": rel})

    zone_id = data.get("zone_id")
    if not isinstance(zone_id, str) or not zone_id.strip():
        findings.append({"level": "ERROR", "code": "ZONE_ID_INVALID", "path": rel})

    policy = data.get("access_policy")
    if policy is None:
        policy = data.get("cross_zone_policy")

    default_mode = None
    if isinstance(policy, dict):
        default_mode = policy.get("default") or policy.get("default_policy") or policy.get("mode")
    elif isinstance(policy, str):
        default_mode = policy

    if default_mode != "deny":
        findings.append({"level": "ERROR", "code": "ZONE_POLICY_NOT_DENY", "path": rel})

    nodes = data.get("nodes")
    if not isinstance(nodes, list) or not nodes:
        findings.append({"level": "ERROR", "code": "ZONE_NODES_EMPTY", "path": rel})
        return findings

    seen_ids: set[str] = set()
    for idx, node in enumerate(nodes):
        if not isinstance(node, dict):
            findings.append({"level": "ERROR", "code": "ZONE_NODE_NOT_OBJECT", "path": f"{rel}#nodes[{idx}]"})
            continue

        missing = REQUIRED_NODE_KEYS - set(node.keys())
        if missing:
            findings.append({"level": "ERROR", "code": "ZONE_NODE_MISSING_KEYS", "path": f"{rel}#nodes[{idx}]"})
            continue

        node_id = node["node_id"]
        if not isinstance(node_id, str) or not node_id.strip():
            findings.append({"level": "ERROR", "code": "ZONE_NODE_ID_EMPTY", "path": f"{rel}#nodes[{idx}]"})
        elif node_id in seen_ids:
            findings.append({"level": "ERROR", "code": "ZONE_NODE_DUPLICATE", "path": f"{rel}:{node_id}"})
        else:
            seen_ids.add(node_id)

        status = node["status"]
        pubkey = node["wireguard_pubkey"]
        if status not in ALLOWED_STATUSES:
            findings.append({"level": "ERROR", "code": "ZONE_NODE_STATUS_INVALID", "path": f"{rel}:{node_id}"})

        if not isinstance(pubkey, str) or not pubkey.strip():
            findings.append({"level": "ERROR", "code": "ZONE_PUBKEY_EMPTY", "path": f"{rel}:{node_id}"})
        elif status == "KNOWN" and pubkey == "UNKNOWN":
            findings.append({"level": "ERROR", "code": "ZONE_KNOWN_PUBKEY_UNKNOWN", "path": f"{rel}:{node_id}"})

    return findings


def validate_adr_contracts(root: Path) -> list[dict]:
    adr_dir = root / "adr"
    if not adr_dir.is_dir():
        return []

    findings: list[dict] = []
    for path in sorted(adr_dir.glob("*.md")):
        if path.name.lower() == "readme.md":
            continue
        rel = str(path.relative_to(root))
        text = path.read_text(encoding="utf-8", errors="replace")

        for field, pattern in ADR_FIELD_PATTERNS.items():
            if not pattern.search(text):
                findings.append({
                    "level": "WARN",
                    "code": f"ADR_MISSING_{field}",
                    "path": rel,
                })

    return findings


def validate_root(root: Path) -> dict:
    findings = []
    missing_dirs = [rel for rel in REQUIRED_DIRS if not (root / rel).is_dir()]
    for rel in missing_dirs:
        findings.append({"level": "ERROR", "code": "MISSING_DIR", "path": rel})

    if not (root / ".gitignore").is_file():
        findings.append({"level": "ERROR", "code": "MISSING_GITIGNORE", "path": ".gitignore"})

    findings.extend(validate_personal_zone_manifest(root))
    findings.extend(validate_adr_contracts(root))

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
    parser.add_argument("--warn-only", action="store_true", help="Show only WARN findings")
    args = parser.parse_args()
    report = validate_root(Path(args.root))
    findings = (
        [f for f in report["findings"] if f.get("level") == "WARN"]
        if args.warn_only
        else report["findings"]
    )
    if args.json:
        filtered_report = dict(report)
        filtered_report["findings"] = findings
        print(json.dumps(filtered_report, indent=2))
    else:
        print(
            f"[validate_layout] ok={report['ok']} docs={report['docs_scanned']} "
            f"missing={len(report['missing_dirs'])} shown={len(findings)}"
        )
        for f in findings:
            print(f"[{f['level']}] {f['code']} {f['path']}")
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
