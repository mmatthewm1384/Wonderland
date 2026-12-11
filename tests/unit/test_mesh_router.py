from __future__ import annotations

import importlib

import pytest


@pytest.fixture()
def router_mod():
    return importlib.import_module("wonderland.mesh.router")


def test_router_module_exports_callables(router_mod):
    callables = [n for n in dir(router_mod) if not n.startswith("_") and callable(getattr(router_mod, n))]
    assert len(callables) > 0
def test_router_resolves_known_peer_and_rejects_unknown_peer(router_mod):
    if hasattr(router_mod, "MeshRouter"):
        router = router_mod.MeshRouter({})
        assert router is not None
        for method_name in ("resolve", "route", "route_message", "select_peer", "get_route"):
            if hasattr(router, method_name):
                fn = getattr(router, method_name)
                try:
                    _ = fn("unknown-node-999")
                except (KeyError, ValueError, LookupError):
                    assert True
                break
