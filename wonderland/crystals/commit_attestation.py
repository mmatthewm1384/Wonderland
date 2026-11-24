#!/usr/bin/env python3
"""
Crystals — Runtime Security Attestation Commit Utility
Located at: wonderland/crystals/commit_attestation.py
"""
import sys
import json
import re
from pathlib import Path

# Ensure workspace root is in sys.path for clean module resolution
WORKSPACE_ROOT = Path(__file__).resolve().parent.parent.parent
if str(WORKSPACE_ROOT) not in sys.path:
    sys.path.insert(0, str(WORKSPACE_ROOT))

import subprocess
from wonderland.crystals.ledger import CrystalLedger

def main():
    print("Executing Spark runtime audit...")
    audit_script = WORKSPACE_ROOT / "wonderland/validation/audit_spark.py"
    
    # 1. Run audit script and capture output
    audit_result = subprocess.run(
        ["python3", str(audit_script)],
        capture_output=True, text=True, check=True
    )
    
    stdout_text = audit_result.stdout.strip()
    
    # 2. Extract the first valid JSON object block via regex
    match = re.search(r'(\{[\s\S]*\})', stdout_text)
    if not match:
        raise ValueError(f"No valid JSON payload found in audit output:\n{stdout_text}")
    
    report_data = json.loads(match.group(1))

    # 3. Initialize ledger and commit attestation
    ledger_root = WORKSPACE_ROOT / "crystals/ledger"
    ledger = CrystalLedger(ledger_root)
    
    spark_id = report_data.get("spark_id", "spark-trixie-01")
    commit_id = ledger.commit_attestation(
        spark_id=spark_id,
        audit_report=report_data,
        message="Automated Veil security invariant attestation (#B00040)"
    )

    print(f"[ATTESTATION COMMITTED] Spark ID: {spark_id}")
    print(f"Commit Hash: {commit_id}")
    print(f"Merkle-DAG HEAD advanced to: {ledger.get_head()}")

if __name__ == "__main__":
    main()
