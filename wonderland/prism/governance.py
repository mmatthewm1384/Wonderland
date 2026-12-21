from pathlib import Path

from wonderland.crystals import CrystalLedger
from wonderland.prism import Artifact, ArtifactState, PrismRegistry


class GovernedPrismRegistry(PrismRegistry):
    def __init__(self, registry_dir: Path | str, ledger: CrystalLedger) -> None:
        super().__init__(registry_dir)
        self.ledger = ledger

    def register_with_provenance(self, artifact: Artifact) -> str:
        """Register an artifact and anchor its creation event in the Crystal ledger."""
        # 1. Commit the registration event to the immutable Crystal Merkle-DAG
        payload = {
            "event": "ARTIFACT_REGISTERED",
            "artifactId": artifact.artifact_id,
            "name": artifact.name,
            "version": artifact.version,
            "contentHash": artifact.content_hash,
            "state": artifact.state.value,
        }
        commit_hash = self.ledger.commit_spark_lifecycle(
            artifact.artifact_id,
            "ARTIFACT_REGISTERED",
            payload,
            message=f"Register artifact {artifact.artifact_id}@{artifact.version}",
        )

        # 2. Bind the Crystal hash as cryptographic provenance
        artifact.provenance_crystal_hash = commit_hash

        # 3. Persist the artifact manifest in PRISM
        self.register(artifact)
        return commit_hash

    def transition_with_provenance(self, artifact_id: str, new_state: ArtifactState) -> Artifact:
        """Transition artifact state and commit a new cryptographic lineage node to Crystal."""
        artifact = self.get(artifact_id)
        if not artifact:
            raise FileNotFoundError(f"Artifact ID '{artifact_id}' not found.")

        old_state = artifact.state
        artifact.transition_to(new_state)

        # Commit state transition event to Crystal ledger
        payload = {
            "event": "ARTIFACT_STATE_TRANSITION",
            "artifactId": artifact.artifact_id,
            "previousState": old_state.value,
            "newState": new_state.value,
            "contentHash": artifact.content_hash,
        }
        commit_hash = self.ledger.commit_spark_lifecycle(
            artifact.artifact_id,
            "ARTIFACT_STATE_TRANSITION",
            payload,
            message=f"Transition {artifact.artifact_id} to {new_state.value}",
        )

        # Update provenance pointer
        artifact.provenance_crystal_hash = commit_hash
        self._save(artifact)
        return artifact
