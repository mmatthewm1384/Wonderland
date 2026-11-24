#!/usr/bin/env python3
"""
Wonderland Crystal Ledger Summarizer
Parses the immutable JSONL evidence ledger, aggregates security events
and unauthorized intrusion attempts, and outputs a structured Markdown report.
"""

from collections import Counter
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

WORKSPACE_ROOT = Path("/Users/Wonderland/wonderland")
LEDGER_PATH = WORKSPACE_ROOT / ".wonderland/crystals/personal-zone/evidence-ledger.jsonl"
REPORT_OUTPUT_PATH = WORKSPACE_ROOT / "reports/security-audit-summary.md"

def generate_summary_report():
    """Reads the Crystal ledger, computes security metrics, and writes a Markdown report."""
    if not LEDGER_PATH.exists():
        print(f"[INFO] Crystal ledger not found at {LEDGER_PATH}. No records to summarize.")
        return

    print(f"[INFO] Parsing ledger records from {LEDGER_PATH}...")
    
    total_events = 0
    event_counts = Counter()
    severity_counts = Counter()
    target_counts = Counter()
    records = []

    with open(LEDGER_PATH, "r", encoding="utf-8") as f:
        for line in f:
            line_str = line.strip()
            if not line_str:
                continue
            try:
                record = json.loads(line_str)
                records.append(record)
                total_events += 1
                event_counts[record.get("event", "UNKNOWN")] += 1
                severity_counts[record.get("severity", "INFO")] += 1
                if "target_environment" in record:
                    target_counts[record["target_environment"]] += 1
            except json.JSONDecodeError:
                continue

    report_timestamp = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    # Build Markdown report content
    markdown_lines = [
        "# Wonderland Personal Zone — Security & Intrusion Audit Report",
        f"**Generated:** {report_timestamp}  ",
        f"**Source Ledger:** `{LEDGER_PATH.relative_to(WORKSPACE_ROOT)}`  ",
        f"**Total Events Logged:** `{total_events}`",
        "",
        "---",
        "",
        "## Executive Summary",
        "This report aggregates recorded security events, environment discovery probes, and unauthorized access containment actions anchored to the Crystal evidence ledger.",
        "",
        "### Event Distribution",
        "| Event Type | Count |",
        "| :--- | :---: |"
    ]

    for event, count in event_counts.items():
        markdown_lines.append(f"| `{event}` | {count} |")

    markdown_lines.extend([
        "",
        "### Severity Breakdown",
        "| Severity Level | Count |",
        "| :--- | :---: |"
    ])

    for severity, count in severity_counts.items():
        markdown_lines.append(f"| `{severity}` | {count} |")

    if target_counts:
        markdown_lines.extend([
            "",
            "### Targeted Environments",
            "| Environment ID | Probes / Attempts |",
            "| :--- | :---: |"
        ])
        for target, count in target_counts.items():
            markdown_lines.append(f"| `{target}` | {count} |")

    markdown_lines.extend([
        "",
        "---",
        "",
        "## Recent Security Events",
        "| Timestamp | Event | Severity | Target / Source | Action Taken |",
        "| :--- | :--- | :---: | :--- | :--- |"
    ])

    # Show last 10 events in reverse chronological order
    for record in reversed(records[-10:]):
        ts = record.get("timestamp", "N/A")
        ev = record.get("event", "UNKNOWN")
        sev = record.get("severity", "INFO")
        target = record.get("target_environment", record.get("source_manifest", "N/A"))
        action = record.get("action_taken", "N/A")
        markdown_lines.append(f"| `{ts}` | `{ev}` | **{sev}** | `{target}` | {action} |")

    markdown_lines.append("")

    # Ensure output directory exists and write report
    REPORT_OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    with open(REPORT_OUTPUT_PATH, "w", encoding="utf-8") as out:
        out.write("\n".join(markdown_lines))

    print(f"[SUCCESS] Security summary report successfully written to: {REPORT_OUTPUT_PATH}")

if __name__ == "__main__":
    generate_summary_report()
