import json

from wonderland.mesh.acls import ACLRule, TailscalePolicy


def test_default_tailscale_policy():
    """Verify that default policy initializes with expected architectural defaults."""
    policy = TailscalePolicy()
    assert "group:architects" in policy.groups
    assert "tag:spark" in policy.tag_owners
    assert len(policy.acls) == 1
    assert policy.acls[0].action == "accept"
    assert "tag:spark" in policy.acls[0].src
    assert "tag:crystal:443" in policy.acls[0].dst


def test_to_hujson_serialization():
    """Verify that policy correctly serializes into valid huJSON with expected keys."""
    policy = TailscalePolicy()
    hujson_str = policy.to_hujson()

    # Parse back to verify valid JSON/huJSON structure
    data = json.loads(hujson_str)
    assert "groups" in data
    assert "tagOwners" in data
    assert "acls" in data
    assert "autoApprovers" in data
    assert data["acls"][0]["action"] == "accept"


def test_custom_acl_rules():
    """Verify that custom rules are correctly incorporated during compilation."""
    custom_rule = ACLRule(action="accept", src=["tag:admin"], dst=["*"])
    policy = TailscalePolicy(acls=[custom_rule])

    assert len(policy.acls) == 1
    assert policy.acls[0].src == ["tag:admin"]
    assert policy.acls[0].dst == ["*"]

    data = json.loads(policy.to_hujson())
    assert data["acls"][0]["src"] == ["tag:admin"]
    assert data["acls"][0]["dst"] == ["*"]
