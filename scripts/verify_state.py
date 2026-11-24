#!/usr/path/to/python3
"""Verification and self-test script for Wonderland StateStore persistence."""

from __future__ import annotations

import tempfile
from pathlib import Path
from app.state_store import StateStore, IntegrityError, SnapshotError


def main() -> None:
    print("[*] Initializing temporary secure workspace for StateStore verification...")
    with tempfile.TemporaryDirectory() as tmpdir:
        store_dir = Path(tmpdir)
        
        # 1. Instantiate store and perform initial mutations
        store = StateStore(store_dir)
        print("[+] Store initialized successfully at genesis hash:", store.head_hash)
        
        # Test 'set' operation
        store.set("system_status", {"status": "active", "mode": "zero-trust"})
        store.set("telemetry", {"nodes": 4, "sync": "encrypted"})
        print(f"[+] Committed 2 mutations. Current sequence: {store.sequence}")
        
        # Test 'get' and 'read_state'
        status = store.get("system_status")
        print(f"[+] Retrieved 'system_status': {status}")
        
        # 2. Test verification and reload integrity
        verification = store.verify()
        assert verification["valid"] is True
        assert verification["events"] == 2
        print(f"[+] Event log verified clean. Head hash: {verification['head_hash']}")
        
        # 3. Test delete operation
        store.delete("telemetry")
        print(f"[+] Executed delete operation. Sequence now: {store.sequence}")
        
        # 4. Re-instantiate store from disk to test persistence reload
        store_reloaded = StateStore(store_dir)
        assert store_reloaded.get("system_status") == {"status": "active", "mode": "zero-trust"}
        assert store_reloaded.get("telemetry") is None
        assert store_reloaded.sequence == 3
        print("[+] Persistence reload and recovery verified successfully!")

    print("[+] All verification checks passed cleanly.")


if __name__ == "__main__":
    main()
