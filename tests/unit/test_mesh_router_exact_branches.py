from __future__ import annotations

import importlib
import subprocess
from types import SimpleNamespace

import pytest


@pytest.fixture()
def router_mod():
    return importlib.import_module("wonderland.mesh.router")


def _config(router_mod, tmp_path):
    return router_mod.MeshConfig(
        socket_path=tmp_path / "gvproxy.sock",
        subnet="192.168.127.0/24",
        gateway="192.168.127.1",
        mtu=1500,
        ssh_port=2223,
    )


def test_verify_prerequisites_missing_gvproxy(router_mod, tmp_path, monkeypatch):
    router = router_mod.MeshRouter(_config(router_mod, tmp_path))
    monkeypatch.setattr(
        subprocess,
        "run",
        lambda *args, **kwargs: SimpleNamespace(stdout=b""),
    )
    with pytest.raises(RuntimeError, match="gvproxy"):
        router.verify_prerequisites()


def test_start_gvproxy_unlinks_existing_socket_and_succeeds(router_mod, tmp_path, monkeypatch):
    cfg = _config(router_mod, tmp_path)
    cfg.socket_path.write_text("stale-socket", encoding="utf-8")
    router = router_mod.MeshRouter(cfg)

    monkeypatch.setattr(router, "verify_prerequisites", lambda: None)
    monkeypatch.setattr(router_mod.time, "sleep", lambda _: None)

    class _FakeProc:
        def __init__(self, sock_path):
            self._sock_path = sock_path
            self.terminated = False

        def poll(self):
            self._sock_path.write_bytes(b"active")
            return None

        def communicate(self):
            return (b"", b"")

        def terminate(self):
            self.terminated = True

    monkeypatch.setattr(
        subprocess,
        "Popen",
        lambda *args, **kwargs: _FakeProc(cfg.socket_path),
    )
    proc = router.start_gvproxy()
    assert proc is not None
    assert cfg.socket_path.exists()
    assert cfg.socket_path.read_bytes() == b"active"


def test_start_gvproxy_early_exit_and_timeout(router_mod, tmp_path, monkeypatch):
    monkeypatch.setattr(router_mod.time, "sleep", lambda _: None)

    cfg_exit = _config(router_mod, tmp_path / "exit")
    cfg_exit.socket_path.parent.mkdir(parents=True, exist_ok=True)
    router_exit = router_mod.MeshRouter(cfg_exit)
    monkeypatch.setattr(router_exit, "verify_prerequisites", lambda: None)

    class _DeadProc:
        def poll(self):
            return 1

        def communicate(self):
            return (b"", b"boom")

        def terminate(self):
            pass

    monkeypatch.setattr(subprocess, "Popen", lambda *args, **kwargs: _DeadProc())
    with pytest.raises(RuntimeError, match="exited unexpectedly"):
        router_exit.start_gvproxy()

    cfg_to = _config(router_mod, tmp_path / "timeout")
    cfg_to.socket_path.parent.mkdir(parents=True, exist_ok=True)
    router_to = router_mod.MeshRouter(cfg_to)
    monkeypatch.setattr(router_to, "verify_prerequisites", lambda: None)

    class _HungProc:
        def __init__(self):
            self.terminated = False

        def poll(self):
            return None

        def terminate(self):
            self.terminated = True

    hung = _HungProc()
    monkeypatch.setattr(subprocess, "Popen", lambda *args, **kwargs: hung)
    with pytest.raises(RuntimeError, match="within timeout"):
        router_to.start_gvproxy()
    assert hung.terminated is True


def test_parse_args_defaults(router_mod, monkeypatch):
    monkeypatch.setattr("sys.argv", ["router.py"])
    args = router_mod.parse_args()
    assert args.action == "start"
    assert args.ssh_port == 2223
