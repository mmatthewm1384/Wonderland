import json
import hashlib
from pathlib import Path

class CrystalLedger:
    # ... existing __init__, get_head, commit_attestation methods ...

    def verify_lineage(self, start_commit_hash: str = None) -> bool:
        """
        Traverse the Merkle-DAG chain from start_commit_hash (or HEAD) 
        back to genesis, verifying object hashes and parent linkages.
        """
        current_hash = start_commit_hash or self.get_head()
        if not current_hash:
            print("[LEDGER VERIFY] No commits found in ledger.")
            return True

        visited = set()
        
        while current_hash:
            if current_hash in visited:
                print(f"[LEDGER ERROR] Cyclic dependency detected at commit: {current_hash}")
                return False
            visited.add(current_hash)

            commit_path = self.commits_dir / current_hash
            if not commit_path.exists():
                print(f"[LEDGER ERROR] Missing commit node: {current_hash}")
                return False

            # 1. Verify commit node hash integrity
            commit_bytes = commit_path.read_bytes()
            computed_commit_hash = hashlib.sha256(commit_bytes).hexdigest()
            if computed_commit_hash != current_hash:
                print(f"[LEDGER ERROR] Commit hash mismatch! Expected {current_hash}, computed {computed_commit_hash}")
                return False

            commit_data = json.loads(commit_bytes.decode("utf-8"))
            object_hash = commit_data.get("object_hash")

            # 2. Verify content-addressed payload object integrity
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

            # Traverse to parent commit
            current_hash = commit_data.get("parent")

        print(f"[LEDGER VERIFY] Lineage integrity verified successfully across {len(visited)} commit(s).")
        return True
