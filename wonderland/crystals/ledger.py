"""
Crystals — Content-Addressed Merkle-DAG Ledger
Located at: wonderland/crystals/ledger.py
"""
import json
import hashlib
from pathlib import Path
from datetime import datetime, timezone
from typing import Optional, Dict, Any

class CrystalLedger:
    def __init__(self, ledger_root: Path):
        self.ledger_root = Path(ledger_root)
        self.objects_dir = self.ledger_root / "objects"
        self.commits_dir = self.ledger_root / "commits"
        self.refs_dir = self.ledger_root / "refs"
        
        # Ensure directory structure exists
        self.objects_dir.mkdir(parents=True, exist_ok=True)
        self.commits_dir.mkdir(parents=True, exist_ok=True)
        self.refs_dir.mkdir(parents=True, exist_ok=True)

    def get_head(self) -> str:
        """Retrieve the current commit hash at HEAD."""
        head_path = self.refs_dir / "HEAD"
        if head_path.exists():
            return head_path.read_text(encoding="utf-8").strip()
        return ""

    def set_head(self, commit_hash: str) -> None:
        """Advance the HEAD reference to a new commit hash."""
        head_path = self.refs_dir / "HEAD"
        head_path.write_text(commit_hash, encoding="utf-8")

    def commit_attestation(self, spark_id: str, audit_report: Dict[str, Any], message: str = "") -> str:
        """
        Store an audit report payload as a content-addressed object, create a commit node
        pointing to the parent HEAD, and advance the ledger HEAD reference.
        """
        # 1. Store content-addressed audit payload
        payload_bytes = json.dumps(audit_report, sort_keys=True).encode("utf-8")
        object_hash = hashlib.sha256(payload_bytes).hexdigest()

        obj_dir = self.objects_dir / object_hash[:2]
        obj_dir.mkdir(parents=True, exist_ok=True)
        obj_path = obj_dir / object_hash[2:]
        obj_path.write_bytes(payload_bytes)

        # 2. Construct commit node linking parent DAG lineage
        parent_hash = self.get_head()
        timestamp = datetime.now(timezone.utc).isoformat()

        commit_data = {
            "parent": parent_hash if parent_hash else None,
            "object_hash": object_hash,
            "spark_id": spark_id,
            "type": "security_attestation",
            "metadata": {
                "aura_accent": "#B00040",
                "timestamp_utc": timestamp
            },
            "message": message or f"Automated Veil security invariant attestation for {spark_id}"
        }

        # 3. Hash and store the commit node
        commit_bytes = json.dumps(commit_data, sort_keys=True).encode("utf-8")
        commit_hash = hashlib.sha256(commit_bytes).hexdigest()
        
        commit_path = self.commits_dir / commit_hash
        commit_path.write_bytes(commit_bytes)

        # 4. Advance HEAD
        self.set_head(commit_hash)
        return commit_hash

    def commit_spark_lifecycle(self, spark_id: str, event_type: str, details: Dict[str, Any], message: str = "") -> str:
        """Commit a Spark micro-VM lifecycle event to the Merkle-DAG ledger."""
        lifecycle_payload = {
            "spark_id": spark_id,
            "event_type": event_type.upper(),
            "details": details,
            "timestamp_utc": datetime.now(timezone.utc).isoformat()
        }
        
        payload_bytes = json.dumps(lifecycle_payload, sort_keys=True).encode("utf-8")
        object_hash = hashlib.sha256(payload_bytes).hexdigest()

        obj_dir = self.objects_dir / object_hash[:2]
        obj_dir.mkdir(parents=True, exist_ok=True)
        obj_path = obj_dir / object_hash[2:]
        obj_path.write_bytes(payload_bytes)

        parent_hash = self.get_head()
        timestamp = datetime.now(timezone.utc).isoformat()

        commit_data = {
            "parent": parent_hash if parent_hash else None,
            "object_hash": object_hash,
            "spark_id": spark_id,
            "type": "spark_lifecycle",
            "metadata": {
                "aura_accent": "#B00040",
                "event_type": event_type.upper()
            },
            "message": message or f"Spark {spark_id} lifecycle event: {event_type.upper()} at {timestamp}"
        }

        commit_bytes = json.dumps(commit_data, sort_keys=True).encode("utf-8")
        commit_hash = hashlib.sha256(commit_bytes).hexdigest()
        
        commit_path = self.commits_dir / commit_hash
        commit_path.write_bytes(commit_bytes)

        self.set_head(commit_hash)
        return commit_hash

    def verify_lineage(self, start_commit_hash: Optional[str] = None) -> bool:
        """Traverse the Merkle-DAG chain from HEAD back to genesis, verifying hashes."""
        current_hash = start_commit_hash or self.get_head()
        if not current_hash:
            print("[LEDGER VERIFY] No commits found in ledger HEAD reference.")
            return True

        visited = set()
        verified_count = 0

        while current_hash:
            if current_hash in visited:
                print(f"[LEDGER ERROR] Cyclic dependency detected at commit: {current_hash}")
                return False
            visited.add(current_hash)

            commit_path = self.commits_dir / current_hash
            if not commit_path.exists():
                print(f"[LEDGER ERROR] Missing commit node: {current_hash}")
                return False

            commit_bytes = commit_path.read_bytes()
            computed_commit_hash = hashlib.sha256(commit_bytes).hexdigest()
            if computed_commit_hash != current_hash:
                print(f"[LEDGER ERROR] Commit hash mismatch! Expected {current_hash}, computed {computed_commit_hash}")
                return False

            commit_data = json.loads(commit_bytes.decode("utf-8"))
            object_hash = commit_data.get("object_hash")

            if object_hash:
                obj_path = self.objects_dir / object_hash[:2] / object_hash[2:]
                if not obj_path.exists():
                    print(f"[LEDGER ERROR] Missing content object {object_hash} for commit {current_hash}")
                    return False
                
                obj_bytes = obj_path.read_bytes()
                computed_obj_hash = hashlib.sha256(obj_bytes).hexdigest()
                if computed_obj_hash != object_hash:
                    print(f"[LEDGER ERROR] Object hash mismatch! Expected {object_hash}, computed {computed_obj_hash}")
                    return False

            verified_count += 1
            current_hash = commit_data.get("parent")

        print(f"[LEDGER VERIFY] Lineage integrity verified successfully across {verified_count} commit(s).")
        return True
