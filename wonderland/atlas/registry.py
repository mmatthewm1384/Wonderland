from dataclasses import dataclass, field
from typing import Any


@dataclass
class DiscoveryEntity:
    entity_id: str
    kind: str  # "crystal", "spark", "artifact", "node"
    name: str
    summary: str
    tags: list[str] = field(default_factory=list)
    metadata: dict[str, Any] = field(default_factory=dict)


class AtlasRegistry:
    def __init__(self) -> None:
        self._entities: dict[str, DiscoveryEntity] = {}

    def index(self, entity: DiscoveryEntity) -> None:
        """Register or update an entity in the universal discovery surface."""
        self._entities[entity.entity_id] = entity

    def get(self, entity_id: str) -> DiscoveryEntity | None:
        return self._entities.get(entity_id)

    def query(self, kind: str | None = None, tag: str | None = None) -> list[DiscoveryEntity]:
        """Filter discovery entities by kind or tags."""
        results = list(self._entities.values())
        if kind:
            results = [e for e in results if e.kind == kind]
        if tag:
            results = [e for e in results if tag in e.tags]
        return results
