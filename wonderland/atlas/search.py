
from wonderland.atlas.registry import AtlasRegistry, DiscoveryEntity


class AtlasSearchEngine:
    def __init__(self, registry: AtlasRegistry) -> None:
        self.registry = registry

    def search(self, query_str: str) -> list[DiscoveryEntity]:
        """Perform case-insensitive keyword search across entity names, IDs, and tags."""
        q = query_str.lower()
        matched = []
        for entity in self.registry.query():
            if (
                q in entity.entity_id.lower()
                or q in entity.name.lower()
                or q in entity.summary.lower()
                or any(q in tag.lower() for tag in entity.tags)
            ):
                matched.append(entity)
        return matched
