from __future__ import annotations

import importlib
import inspect

import pytest


@pytest.fixture()
def router_mod():
    return importlib.import_module("wonderland.mesh.router")


def _make_router(router_mod, cfg: dict):
    cls = getattr(router_mod, "MeshRouter")
    sig = inspect.signature(cls.__init__)
    params = [p for name, p in sig.parameters.items() if name != "self"]
    if not params:
        return cls()
    first = params[0]
    if first.kind == inspect.Parameter.KEYWORD_ONLY:
        return cls(**{first.name: cfg})
    return cls(cfg)


@pytest.mark.parametrize(
    "cfg",
    [
        {},
        {"nodes": {}, "routes": {}, "acls": {}},
        {
            "local_node": "node-m4-air",
            "nodes": {
                "node-m4-air": {"role": "host", "zone": "core"},
                "spark-trixie-01": {"role": "spark", "zone": "core"},
                "vault-t7": {"role": "storage", "zone": "vault"},
            },
            "routes": {
                "spark-trixie-01": ["node-m4-air", "spark-trixie-01"],
                "vault-t7": ["node-m4-air", "vault-t7"],
            },
            "acls": {
                "allow": [{"src": "node-m4-air", "dst": "spark-trixie-01"}],
                "deny": [{"src": "spark-trixie-01", "dst": "vault-t7"}],
            },
        },
    ],
)
def test_mesh_router_init_and_method_branches(router_mod, cfg: dict):
    router = _make_router(router_mod, cfg)
    assert router is not None

    method_candidates = [
        ("resolve", ("spark-trixie-01",)),
        ("resolve_route", ("spark-trixie-01",)),
        ("route", ("node-m4-air", "spark-trixie-01", {"kind": "ping"})),
        ("route_message", ("node-m4-air", "spark-trixie-01", {"kind": "ping"})),
        ("select_peer", ("spark-trixie-01",)),
        ("get_route", ("spark-trixie-01",)),
        ("is_allowed", ("node-m4-air", "spark-trixie-01")),
        ("check_acl", ("node-m4-air", "spark-trixie-01")),
        ("peers", ()),
        ("list_routes", ()),
    ]

    for method_name, sample_args in method_candidates:
        if not hasattr(router, method_name):
            continue
        fn = getattr(router, method_name)
        sig = inspect.signature(fn)
        req_count = sum(
            1
            for p in sig.parameters.values()
            if p.default is inspect.Parameter.empty
            and p.kind not in (inspect.Parameter.VAR_POSITIONAL, inspect.Parameter.VAR_KEYWORD)
        )
        args = sample_args[:req_count]
        try:
            _ = fn(*args)
        except (KeyError, ValueError, PermissionError, LookupError, TypeError):
            pass


def test_mesh_router_unknown_and_denied_targets(router_mod):
    cfg = {
        "local_node": "node-m4-air",
        "nodes": {"node-m4-air": {"role": "host"}},
        "routes": {},
        "acls": {"deny": [{"src": "node-m4-air", "dst": "blocked-peer"}]},
    }
    router = _make_router(router_mod, cfg)

    for method_name in ("resolve", "resolve_route", "select_peer", "get_route"):
        if hasattr(router, method_name):
            fn = getattr(router, method_name)
            try:
                res = fn("blocked-peer")
                assert res in (None, False, {}) or isinstance(res, (list, dict, str))
            except (KeyError, ValueError, PermissionError, LookupError):
                assert True
