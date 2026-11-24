#!/usr/bin/env python3
"""
Crystals — Network Router State Commit Utility
Located at: wonderland/crystals/commit_router.py
"""
import sys
import json
from pathlib import Path

WORKSPACE_ROOT = Path(__file__).resolve().parent.parent.parent
if str(WORKSPACE_ROOT) not in sys.path:
    sys.path.insert(0, str(WORKSPACE_ROOT))

from wonderland.crystals.ledger import CrystalLedger

def main():
    ledger_root = WORKSPACE_ROOT / "wonderland/crystals/ledger"
    ledger = CrystalLedger(ledger_root)

    router_state = {
        "subsystem": "Crystal Mesh",
        "backend": "gvproxy",
        "socket_path": "/tmp/gvproxy.sock",
        "subnet": "192.168.127.0/24",
        "gateway": "192.168.127.1",
        "ssh_port": 2223,
        "status": "INITIALIZED"
    }

    commit_id = ledger.commit_attestation(
        spark_id="mesh-router-01",
        audit_report=router_state,
        message="Crystal Mesh network router initialization state (#B00040)"
    )

    print(f"[ROUTER COMMITTED] Merkle-DAG HEAD advanced to: {commit_id}")

if __name__ == "__main__":
    main()
