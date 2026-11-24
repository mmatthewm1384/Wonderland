#!/usr/bin/env python3
"""
Crystals — Merkle-DAG Lineage Verification Utility
Located at: wonderland/crystals/verify_ledger.py
"""
import sys
from pathlib import Path

# Ensure workspace root is in sys.path
WORKSPACE_ROOT = Path(__file__).resolve().parent.parent.parent
if str(WORKSPACE_ROOT) not in sys.path:
    sys.path.insert(0, str(WORKSPACE_ROOT))

from wonderland.crystals.ledger import CrystalLedger

def main():
    ledger_root = WORKSPACE_ROOT / "crystals/ledger"
    ledger = CrystalLedger(ledger_root)

    print("Executing Crystal ledger Merkle-DAG lineage verification...")
    is_valid = ledger.verify_lineage()

    if is_valid:
        print("\n[LEDGER STATUS] Merkle-DAG Lineage Verification: PASSED")
        sys.exit(0)
    else:
        print("\n[LEDGER STATUS] Merkle-DAG Lineage Verification: FAILED")
        sys.exit(1)

if __name__ == "__main__":
    main()
