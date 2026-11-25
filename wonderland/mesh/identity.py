import hashlib
import hmac
from dataclasses import dataclass


@dataclass
class NodeIdentity:
    node_id: str
    pubkey: str
    tags: list[str]
    is_posture_compliant: bool


class ZeroTrustIdentityVerifier:
    def __init__(self, shared_secret: bytes) -> None:
        self.shared_secret = shared_secret

    def verify_node_handshake(self, identity: NodeIdentity, signature: str) -> bool:
        """Verify cryptographic challenge signature and posture compliance."""
        if not identity.is_posture_compliant:
            return False

        # Compute expected HMAC signature over node public key & ID
        message = f"{identity.node_id}:{identity.pubkey}".encode()
        expected_sig = hmac.new(self.shared_secret, message, hashlib.sha256).hexdigest()

        return hmac.compare_digest(expected_sig, signature)
