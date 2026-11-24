import hashlib
import json
from dataclasses import dataclass, field
from typing import Any


@dataclass
class CrystalNode:
    payload: dict[str, Any]
    parents: list[str] = field(default_factory=list)
    timestamp: float = 0.0
    author: str = "wonderland-kernel"
    hash: str = field(init=False)

    def __post_init__(self) -> None:
        self.hash = self.compute_hash()

    def compute_hash(self) -> str:
        """Compute content-addressed SHA-256 hash of the node."""
        canonical_data = {
            "payload": self.payload,
            "parents": sorted(self.parents),
            "timestamp": self.timestamp,
            "author": self.author,
        }
        serialized = json.dumps(canonical_data, sort_keys=True).encode("utf-8")
        return hashlib.sha256(serialized).hexdigest()

    def to_dict(self) -> dict[str, Any]:
        return {
            "hash": self.hash,
            "parents": self.parents,
            "timestamp": self.timestamp,
            "author": self.author,
            "payload": self.payload,
        }
