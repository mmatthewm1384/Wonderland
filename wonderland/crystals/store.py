import json
from pathlib import Path

from wonderland.crystals.node import CrystalNode


class CrystalStore:
    def __init__(
        self, storage_dir: Path | str = "/Users/Wonderland/wonderland/data/crystals"
    ) -> None:
        self.storage_dir = Path(storage_dir)
        self.storage_dir.mkdir(parents=True, exist_ok=True)

    def put(self, node: CrystalNode) -> str:
        """Atomically persist a CrystalNode to content-addressed storage."""
        target_path = self.storage_dir / f"{node.hash}.json"
        if not target_path.exists():
            tmp_path = target_path.with_suffix(".tmp")
            with open(tmp_path, "w", encoding="utf-8") as f:
                json.dump(node.to_dict(), f, indent=2)
            tmp_path.rename(target_path)
        return node.hash

    def get(self, node_hash: str) -> CrystalNode | None:
        """Retrieve and reconstitute a CrystalNode by its hash."""
        target_path = self.storage_dir / f"{node_hash}.json"
        if not target_path.exists():
            return None

        with open(target_path, encoding="utf-8") as f:
            data = json.load(f)

        node = CrystalNode(
            payload=data["payload"],
            parents=data["parents"],
            timestamp=data["timestamp"],
            author=data["author"],
        )
        # Ensure hash integrity
        if node.hash != node_hash:
            raise ValueError(
                f"Integrity violation: stored hash {node_hash} does not match computed hash {node.hash}"
            )
        return node
