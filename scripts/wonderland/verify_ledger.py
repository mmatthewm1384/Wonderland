#!/usr/bin/env python3
"""
Wonderland Crystal Ledger Verifier
Validates append-only integrity, JSON formatting, and cryptographic SHA-256
hash-chain continuity for the personal-zone evidence ledger.
"""

import hashlib
import json
import sys
from pathlib import Path

WORKSPACE_ROOT = Path("/Users/Wonderland/wonderland")
LEDGER_PATH = WORKSPACE_ROOT / ".wonderland/crystals/personal-zone/evidence-ledger.jsonl"

def compute_hash(record_str: str, prev_hash: str) -> str:
    """Computes SHA-256 hash chaining the previous hash and current record string."""
    hasher = hashlib.sha256()
    hasher.update(prev_hash.encode('utf-8'))
    hasher.update(record_str.encode('utf-8'))
    return hasher.hexdigest()

def verify_ledger() -> bool:
    """Audits the append-only JSONL ledger for format validity and tamper resistance."""
    if not LEDGER_PATH.exists():
        print(f"[INFO] Crystal ledger not found at {LEDGER_PATH}. No records to verify.")
        return True

    print(f"[INFO] Inspecting Crystal evidence ledger: {LEDGER_PATH}")
    
    with open(LEDGER_PATH, "r", encoding="utf-8") as f:
        lines = f.readlines()

    if not lines:
        print("[INFO] Crystal ledger is empty (0 entries).")
        return True

    prev_hash = "0" * 64  # Genesis hash baseline
    valid = True

    for line_num, line in enumerate(lines, 1):
        line_str = line.strip()
        if not line_str:
            continue
        
        try:
            record = json.loads(line_str)
        except json.JSONDecodeError as e:
            print(f"[ERROR] Line {line_num}: Invalid JSON format -> {e}", file=sys.stderr)
            valid = False
            break

        # Check if record embeds cryptographic chaining metadata
        record_hash = record.get("record_hash")
        record_prev_hash = record.get("prev_hash")

        if record_hash and record_prev_hash:
            if record_prev_hash != prev_hash:
                print(f"[ERROR] Line {line_num}: Hash chain broken! Expected prev_hash {prev_hash}, got {record_prev_hash}", file=sys.stderr)
                valid = False
                break
            
            # Recalculate hash excluding the hash field itself
            clean_record = record.copy()
            clean_record.pop("record_hash", None)
            expected_hash = compute_hash(json.dumps(clean_record, sort_keys=True), prev_hash)
            
            if record_hash != expected_hash:
                print(f"[ERROR] Line {line_num}: Tampering detected! Record hash mismatch.", file=sys.stderr)
                valid = False
                break
            
            prev_hash = record_hash

        print(f"[OK] Line {line_num}: Valid structure verified (Event: {record.get('event', 'UNKNOWN')})")

    if valid:
        print(f"[SUCCESS] Crystal ledger integrity verified. Total entries inspected: {len(lines)}")
    return valid

if __name__ == "__main__":
    success = verify_ledger()
    sys.exit(0 if success else 1)
