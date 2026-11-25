import json
from pathlib import Path

from wonderland.prism.artifact import Artifact
from wonderland.prism.lifecycle import ArtifactState


class PrismRegistry:
    def __init__(
        self, registry_dir: Path | str = "/Users/Wonderland/wonderland/data/prism"
    ) -> None:
        self.registry_dir = Path(registry_dir)
        self.registry_dir.mkdir(parents=True, exist_ok=True)

    def register(self, artifact: Artifact) -> None:
        """Persist a new artifact manifest in the registry."""
        target_path = self.registry_dir / f"{artifact.artifact_id}.json"
        if target_path.exists():
            raise FileExistsError(f"Artifact ID '{artifact.artifact_id}' already registered.")

        self._save(artifact)

    def get(self, artifact_id: str) -> Artifact | None:
        """Retrieve an artifact record by its ID."""
        target_path = self.registry_dir / f"{artifact_id}.json"
        if not target_path.exists():
            return None

        with open(target_path, encoding="utf-8") as f:
            data = json.load(f)

        return Artifact(
            artifact_id=data["artifactId"],
            name=data["name"],
            version=data["version"],
            content_hash=data["contentHash"],
            state=ArtifactState(data["state"]),
            metadata=data["metadata"],
            provenance_crystal_hash=data["provenanceCrystalHash"],
            created_at=data["createdAt"],
            updated_at=data["updatedAt"],
        )

    def update_state(self, artifact_id: str, new_state: ArtifactState) -> Artifact:
        """Transition an artifact's lifecycle state and persist the update."""
        artifact = self.get(artifact_id)
        if not artifact:
            raise FileNotFoundError(f"Artifact ID '{artifact_id}' not found.")

        artifact.transition_to(new_state)
        self._save(artifact)
        return artifact

    def _save(self, artifact: Artifact) -> None:
        target_path = self.registry_dir / f"{artifact.artifact_id}.json"
        tmp_path = target_path.with_suffix(".tmp")
        with open(tmp_path, "w", encoding="utf-8") as f:
            json.dump(artifact.to_dict(), f, indent=2)
        tmp_path.rename(target_path)
