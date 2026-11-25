import time
from dataclasses import dataclass, field
from typing import Any

from wonderland.prism.lifecycle import ArtifactState, validate_transition


@dataclass
class Artifact:
    artifact_id: str
    name: str
    version: str
    content_hash: str
    state: ArtifactState = ArtifactState.DRAFT
    metadata: dict[str, Any] = field(default_factory=dict)
    provenance_crystal_hash: str | None = None
    created_at: float = field(default_factory=time.time)
    updated_at: float = field(default_factory=time.time)

    def transition_to(self, new_state: ArtifactState) -> None:
        """Atomically transition artifact state with validation."""
        validate_transition(self.state, new_state)
        self.state = new_state
        self.updated_at = time.time()

    def to_dict(self) -> dict[str, Any]:
        return {
            "artifactId": self.artifact_id,
            "name": self.name,
            "version": self.version,
            "contentHash": self.content_hash,
            "state": self.state.value,
            "metadata": self.metadata,
            "provenanceCrystalHash": self.provenance_crystal_hash,
            "createdAt": self.created_at,
            "updatedAt": self.updated_at,
        }
