import json
from dataclasses import dataclass, field


@dataclass
class ACLRule:
    action: str
    src: list[str]
    dst: list[str]


@dataclass
class TailscalePolicy:
    groups: dict[str, list[str]] = field(
        default_factory=lambda: {"group:architects": ["matthew@wonderland.internal"]}
    )
    tag_owners: dict[str, list[str]] = field(
        default_factory=lambda: {
            "tag:spark": ["group:architects"],
            "tag:crystal": ["group:architects"],
        }
    )
    acls: list[ACLRule] = field(
        default_factory=lambda: [
            # Default least-privilege rule: allow Sparks to write to Crystals only on designated ports
            ACLRule(action="accept", src=["tag:spark"], dst=["tag:crystal:443", "tag:crystal:8443"])
        ]
    )
    auto_approvers: dict[str, list[str]] = field(default_factory=dict)

    def to_hujson(self) -> str:
        """Compile policy into human-readable JSON (huJSON) format for Tailscale."""
        policy_dict = {
            "groups": self.groups,
            "tagOwners": self.tag_owners,
            "acls": [{"action": r.action, "src": r.src, "dst": r.dst} for r in self.acls],
            "autoApprovers": self.auto_approvers,
        }
        return json.dumps(policy_dict, indent=2)
