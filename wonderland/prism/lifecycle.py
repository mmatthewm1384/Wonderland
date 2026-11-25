from enum import StrEnum


class ArtifactState(StrEnum):
    DRAFT = "draft"
    STAGED = "staged"
    VERIFIED = "verified"
    PUBLISHED = "published"
    DEPRECATED = "deprecated"
    REVOKED = "revoked"


class LifecycleTransitionError(Exception):
    """Raised when an invalid artifact lifecycle state transition is attempted."""

    pass


# Valid state transition graph
VALID_TRANSITIONS: dict[ArtifactState, set[ArtifactState]] = {
    ArtifactState.DRAFT: {ArtifactState.STAGED, ArtifactState.REVOKED},
    ArtifactState.STAGED: {ArtifactState.VERIFIED, ArtifactState.DRAFT, ArtifactState.REVOKED},
    ArtifactState.VERIFIED: {
        ArtifactState.PUBLISHED,
        ArtifactState.DEPRECATED,
        ArtifactState.REVOKED,
    },
    ArtifactState.PUBLISHED: {ArtifactState.DEPRECATED, ArtifactState.REVOKED},
    ArtifactState.DEPRECATED: {ArtifactState.REVOKED},
    ArtifactState.REVOKED: set(),  # Terminal state
}


def validate_transition(current: ArtifactState, target: ArtifactState) -> None:
    if target not in VALID_TRANSITIONS.get(current, set()):
        raise LifecycleTransitionError(
            f"Invalid transition from '{current.value}' to '{target.value}'."
        )
