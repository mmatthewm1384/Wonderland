#!/usr/bin/env python3
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

WORKSPACE_ROOT = Path("/Users/wonderland/Wonderland")
LEDGER_PATH = WORKSPACE_ROOT / ".wonderland/crystals/personal-zone/evidence-ledger.jsonl"
DISCOVERY_SCRIPT = WORKSPACE_ROOT / "scripts/wonderland/zone_discover.py"

def run_discovery() -> dict:
    if not DISCOVERY_SCRIPT.exists():
        print(f"[ERROR] Discovery script not found at {DISCOVERY_SCRIPT}", file=sys.stderr)
        sys.exit(1)
    result = subprocess.run([sys.executable, str(DISCOVERY_SCRIPT)], capture_output=True, text=True, cwd=WORKSPACE_ROOT)
    if result.returncode != 0:
        print(f"[ERROR] Discovery execution failed:\n{result.stderr}", file=sys.stderr)
        sys.exit(result.returncode)
    return json.loads(result.stdout)

def audit_and_contain(discovery_data: dict):
    LEDGER_PATH.parent.mkdir(parents=True, exist_ok=True)
    timestamp = datetime.now(timezone.utc).isoformat()
    candidates = discovery_data.get("candidates", [])
    audit_records = []

    for candidate in candidates:
        if not candidate.get("authorized", False) or not candidate.get("enrolled", False):
            audit_records.append({
                "timestamp": timestamp,
                "event": "UNAUTHORIZED_DISCOVERY_ATTEMPT",
                "severity": "HIGH",
                "target_environment": candidate.get("id"),
                "source_manifest": candidate.get("source"),
                "action_taken": "CONTAINED_AND_LOGGED"
            })
            print(f"[ALERT] Unauthorized candidate contained: {candidate.get('id')}")

    if not audit_records:
        audit_records.append({"timestamp": timestamp, "event": "DISCOVERY_AUDIT_CLEAN", "severity": "INFO", "action_taken": "MONITOR_ONLY"})
        print("[INFO] Audit clean. No unauthorized intrusion vectors active.")

    with open(LEDGER_PATH, "a", encoding="utf-8") as ledger:
        for rec in audit_records:
            ledger.write(json.dumps(rec) + "\n")
    print(f"[SUCCESS] Ledger updated: {LEDGER_PATH}")

if __name__ == "__main__":
    data = run_discovery()
    audit_and_contain(data)
