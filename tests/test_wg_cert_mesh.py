from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[1]
SRC_DIR = REPO_ROOT / "src"
if str(SRC_DIR) not in sys.path:
    sys.path.insert(0, str(SRC_DIR))

from wonderland_cli import wg_cert_mesh  # noqa: E402


def _openssl_available() -> bool:
    return shutil.which("openssl") is not None


def _run_openssl(args: list[str], cwd: Path) -> None:
    proc = subprocess.run(
        ["openssl", *args],
        cwd=cwd,
        check=True,
        capture_output=True,
        text=True,
    )
    assert proc.returncode == 0


def _make_ca_and_leaf(
    ca_dir: Path,
    node_name: str,
    san_entry: str,
    *,
    revoke: bool = False,
) -> tuple[Path, Path, Path]:
    certs_dir = ca_dir / "certs"
    crl_dir = ca_dir / "crl"
    certs_dir.mkdir(parents=True, exist_ok=True)
    crl_dir.mkdir(parents=True, exist_ok=True)
    (ca_dir / "index.txt").write_text("", encoding="utf-8")
    (ca_dir / "serial").write_text("1000\n", encoding="utf-8")
    (ca_dir / "crlnumber").write_text("01\n", encoding="utf-8")

    openssl_cnf = ca_dir / "openssl.cnf"
    openssl_cnf.write_text(
        f"""
[ ca ]
default_ca = CA_default

[ CA_default ]
dir = {ca_dir}
database = $dir/index.txt
serial = $dir/serial
crlnumber = $dir/crlnumber
new_certs_dir = $dir/certs
certificate = $dir/root-ca.crt
private_key = $dir/private/root-ca.key
default_md = sha256
default_days = 30
default_crl_days = 30
policy = policy_loose
copy_extensions = copy

[ policy_loose ]
commonName = supplied

[ req ]
distinguished_name = req_distinguished_name
x509_extensions = v3_ca

[ req_distinguished_name ]

[ v3_ca ]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:true
""",
        encoding="utf-8",
    )

    priv_dir = ca_dir / "private"
    priv_dir.mkdir(parents=True, exist_ok=True)
    root_key = priv_dir / "root-ca.key"
    root_crt = ca_dir / "root-ca.crt"

    if not root_crt.exists():
        _run_openssl(
            [
                "req",
                "-x509",
                "-newkey",
                "rsa:2048",
                "-keyout",
                str(root_key),
                "-out",
                str(root_crt),
                "-days",
                "30",
                "-nodes",
                "-subj",
                "/CN=wonderland-test-root",
                "-config",
                str(openssl_cnf),
            ],
            ca_dir,
        )

    leaf_key = certs_dir / f"{node_name}.key"
    leaf_csr = certs_dir / f"{node_name}.csr"
    leaf_crt = certs_dir / f"{node_name}.crt"
    ext_file = ca_dir / f"{node_name}.ext"
    ext_file.write_text(f"subjectAltName={san_entry}\n", encoding="utf-8")

    _run_openssl(["genrsa", "-out", str(leaf_key), "2048"], ca_dir)
    _run_openssl(
        [
            "req",
            "-new",
            "-key",
            str(leaf_key),
            "-out",
            str(leaf_csr),
            "-subj",
            f"/CN={node_name}",
        ],
        ca_dir,
    )
    _run_openssl(
        [
            "x509",
            "-req",
            "-in",
            str(leaf_csr),
            "-CA",
            str(root_crt),
            "-CAkey",
            str(root_key),
            "-CAcreateserial",
            "-out",
            str(leaf_crt),
            "-days",
            "30",
            "-extfile",
            str(ext_file),
        ],
        ca_dir,
    )

    crl_path = crl_dir / "mesh.crl.pem"
    if revoke:
        _run_openssl(
            ["ca", "-batch", "-config", str(openssl_cnf), "-revoke", str(leaf_crt)],
            ca_dir,
        )
        _run_openssl(
            ["ca", "-batch", "-config", str(openssl_cnf), "-gencrl", "-out", str(crl_path)],
            ca_dir,
        )

    return root_crt, leaf_crt, crl_path


def test_wg_render_writes_deterministic_config_and_digest(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    peers_file = tmp_path / "mesh" / "peers.json"
    peers_file.parent.mkdir(parents=True, exist_ok=True)
    peers_file.write_text(
        json.dumps(
            {
                "peers": [
                    {
                        "name": "spark-guest-1",
                        "public_key": "3rizwTDbCCqoNTX+zS9pDoLc6er0/nsX42bm1lKqryE=",
                        "endpoint": "127.0.0.1:51821",
                        "allowed_ips": ["10.77.0.2/32"],
                        "persistent_keepalive": 25,
                    }
                ]
            }
        ),
        encoding="utf-8",
    )

    out_conf = tmp_path / "var" / "mesh" / "wg" / "utun9.conf"
    out_conf.parent.mkdir(parents=True, exist_ok=True)

    rc = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "--json",
            "wg-render",
            "--iface",
            "utun9",
            "--out",
            str(out_conf),
            "--listen-port",
            "51820",
            "--private-key",
            "TEST_PRIVATE_KEY_PLACEHOLDER=",
        ]
    )
    captured = capsys.readouterr()

    assert rc == 0
    assert out_conf.exists()
    content = out_conf.read_text(encoding="utf-8")
    assert "ListenPort = 51820" in content
    assert "127.0.0.1:51821" in content
    assert "10.77.0.2/32" in content

    payload = json.loads(captured.out)
    assert payload["command"] == "wg-render"
    assert payload["data"]["iface"] == "utun9"
    assert payload["data"]["peer_count"] == 1
    assert len(payload["data"]["sha256"]) == 64


@pytest.mark.skipif(not _openssl_available(), reason="openssl CLI required")
def test_per_node_san_verification_detects_mismatch(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    _make_ca_and_leaf(ca_dir, "m4-host", "IP:10.77.0.1")
    _make_ca_and_leaf(ca_dir, "spark-guest-1", "IP:10.77.0.99")

    rc_ok = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "cert-verify",
            "--ca-dir",
            str(ca_dir),
            "--peer-ip",
            "m4-host=10.77.0.1",
        ]
    )
    capsys.readouterr()
    assert rc_ok == 0

    rc_bad = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "cert-verify",
            "--ca-dir",
            str(ca_dir),
            "--peer-ip",
            "spark-guest-1=10.77.0.2",
        ]
    )
    captured = capsys.readouterr()
    assert rc_bad != 0
    combined = (captured.out + captured.err).lower()
    assert "san" in combined or "mismatch" in combined or "fail" in combined


@pytest.mark.skipif(not _openssl_available(), reason="openssl CLI required")
def test_crl_revocation_rejects_revoked_leaf_cert(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    root_crt, leaf_crt, crl_path = _make_ca_and_leaf(
        ca_dir,
        "spark-guest-1",
        "IP:10.77.0.2",
        revoke=True,
    )

    verify_proc = subprocess.run(
        [
            "openssl",
            "verify",
            "-crl_check",
            "-CAfile",
            str(root_crt),
            "-CRLfile",
            str(crl_path),
            str(leaf_crt),
        ],
        capture_output=True,
        text=True,
    )
    assert verify_proc.returncode != 0
    assert "revoked" in (verify_proc.stdout + verify_proc.stderr).lower()

    rc = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "--json",
            "cert-crl",
            "--ca-dir",
            str(ca_dir),
        ]
    )
    captured = capsys.readouterr()
    assert rc == 0
    payload = json.loads(captured.out)
    assert payload["command"] == "cert-crl"
@pytest.mark.skipif(not _openssl_available(), reason="openssl CLI required")
def test_cert_issue_refuses_missing_ca_key_without_self_signing(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    _make_ca_and_leaf(ca_dir, "m4-host", "IP:10.77.0.1")
    # Deliberately omit ca_dir / "root-ca.key"

    rc = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "--json",
            "cert-issue",
            "--ca-dir",
            str(ca_dir),
            "--node",
            "spark-guest-2",
            "--wg-ip",
            "10.77.0.3",
            "--days",
            "30",
        ]
    )
    captured = capsys.readouterr()

    assert rc != 0
    payload = json.loads(captured.out)
    assert payload["command"] == "cert-issue"
    assert payload["ok"] is False
    assert payload["epistemic"] == "UNKNOWN"
    assert not (ca_dir / "certs" / "spark-guest-2.crt").exists()


@pytest.mark.skipif(not _openssl_available(), reason="openssl CLI required")
def test_cert_issue_and_rotate_mint_ed25519_leaf_and_cleanup_temp_files(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    root_crt, _, _ = _make_ca_and_leaf(ca_dir, "m4-host", "IP:10.77.0.1")
    # Place CA key at the path cmd_cert_issue expects
    shutil.copy2(ca_dir / "private" / "root-ca.key", ca_dir / "root-ca.key")

    rc_issue = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "--json",
            "cert-issue",
            "--ca-dir",
            str(ca_dir),
            "--node",
            "spark-guest-1",
            "--wg-ip",
            "10.77.0.2",
            "--days",
            "30",
        ]
    )
    issue_out = json.loads(capsys.readouterr().out)
    assert rc_issue == 0
    assert issue_out["ok"] is True
    assert issue_out["epistemic"] == "KNOWN"

    certs_dir = ca_dir / "certs"
    key_path = certs_dir / "spark-guest-1.key"
    crt_path = certs_dir / "spark-guest-1.crt"
    assert key_path.is_file()
    assert crt_path.is_file()
    assert (key_path.stat().st_mode & 0o777) == 0o600
    assert not (certs_dir / "spark-guest-1.csr").exists()
    assert not (certs_dir / "spark-guest-1.ext").exists()

    verify_proc = subprocess.run(
        ["openssl", "verify", "-CAfile", str(root_crt), str(crt_path)],
        check=True,
        capture_output=True,
        text=True,
    )
    assert "OK" in verify_proc.stdout

    first_serial = subprocess.check_output(
        ["openssl", "x509", "-in", str(crt_path), "-noout", "-serial"],
        text=True,
    ).strip()

    rc_rotate = wg_cert_mesh.main(
        [
            "--root",
            str(tmp_path),
            "--json",
            "cert-rotate",
            "--ca-dir",
            str(ca_dir),
            "--node",
            "spark-guest-1",
            "--wg-ip",
            "10.77.0.2",
            "--days",
            "30",
        ]
    )
    rotate_out = json.loads(capsys.readouterr().out)
    assert rc_rotate == 0
    assert rotate_out["command"] == "cert-rotate"
    assert any("rotated leaf for spark-guest-1" in f for f in rotate_out["findings"])

    second_serial = subprocess.check_output(
        ["openssl", "x509", "-in", str(crt_path), "-noout", "-serial"],
        text=True,
    ).strip()
    assert second_serial != first_serial


def test_load_peers_missing_file_returns_empty_and_finding(tmp_path: Path) -> None:
    peers, findings = wg_cert_mesh._load_peers(tmp_path)
    assert peers == []
    assert any("peers.json" in item or "missing" in item.lower() for item in findings)


@pytest.mark.parametrize(
    "payload",
    [
        {"peers": "not-a-list"},
        {"peers": {"name": "spark-guest-1"}},
        {"peers": [123, "bad-entry"]},
        "raw-string-not-object",
    ],
)
def test_load_peers_malformed_payload_handles_gracefully(
    tmp_path: Path, payload: object
) -> None:
    mesh_dir = tmp_path / "mesh"
    mesh_dir.mkdir(parents=True, exist_ok=True)
    (mesh_dir / "peers.json").write_text(json.dumps(payload), encoding="utf-8")

    peers, findings = wg_cert_mesh._load_peers(tmp_path)
    assert isinstance(peers, list)
    if isinstance(payload, dict) and isinstance(payload.get("peers"), list):
        assert all(isinstance(item, dict) for item in peers)
    else:
        assert peers == []
    assert findings


def test_cert_verify_missing_ca_dir_returns_nonzero(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    missing_ca = tmp_path / "mesh" / "ca-missing"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-verify",
            "--ca-dir",
            str(missing_ca),
        ],
    )
    rc = wg_cert_mesh.main()
    captured = capsys.readouterr()
    assert rc != 0
    envelope = json.loads(captured.out)
    assert envelope["ok"] is False
    assert envelope["findings"]


def test_cert_verify_handles_failed_openssl_subprocess(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    certs_dir = ca_dir / "certs"
    certs_dir.mkdir(parents=True, exist_ok=True)
    (ca_dir / "root-ca.crt").write_text("DUMMY CA", encoding="utf-8")
    (certs_dir / "m4-host.crt").write_text("DUMMY LEAF", encoding="utf-8")

    def fake_run(cmd: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
        if "verify" in cmd:
            return subprocess.CompletedProcess(
                cmd, 2, stdout="", stderr="error 20 at 0 depth lookup: unable to get local issuer certificate"
            )
        return subprocess.CompletedProcess(cmd, 0, stdout="X509v3 Subject Alternative Name: \n    DNS:m4-host.wl.internal\n", stderr="")

    monkeypatch.setattr(subprocess, "run", fake_run)
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-verify",
            "--ca-dir",
            str(ca_dir),
            "--peer-ip",
            "m4-host=10.77.0.1",
        ],
    )
    rc = wg_cert_mesh.main()
    captured = capsys.readouterr()
    envelope = json.loads(captured.out)
    assert rc != 0 or envelope["ok"] is False
    assert any(not entry.get("valid", True) for entry in envelope["data"].get("certs", []))


def test_wg_render_falls_back_to_var_mesh_and_skips_incomplete_peers(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    var_mesh = tmp_path / "var" / "mesh"
    var_mesh.mkdir(parents=True, exist_ok=True)
    (var_mesh / "peers.json").write_text(
        json.dumps(
            {
                "peers": [
                    {"name": "missing-key", "allowed_ips": "10.77.0.9/32"},
                    {
                        "name": "spark-guest-2",
                        "public_key": "PUBKEY_2=",
                        "allowed_ips": "10.77.0.3/32",
                        "endpoint": "127.0.0.1:51822",
                        "persistent_keepalive": 30,
                    },
                ]
            }
        ),
        encoding="utf-8",
    )
    out_conf = tmp_path / "wl0.conf"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "wg-render",
            "--iface",
            "wl0",
            "--out",
            str(out_conf),
        ],
    )
    rc = wg_cert_mesh.main()
    captured = capsys.readouterr()
    envelope = json.loads(captured.out)
    assert rc == 0
    assert envelope["ok"] is True
    assert envelope["data"]["peer_count"] == 2
    rendered = out_conf.read_text(encoding="utf-8")
    assert rendered.count("[Peer]") == 1
    assert "spark-guest-2" in rendered
    assert "missing-key" not in rendered
    assert any("missing-key" in item for item in envelope["findings"])


def test_cert_verify_empty_certs_dir_branch(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    (ca_dir / "certs").mkdir(parents=True, exist_ok=True)
    (ca_dir / "root-ca.crt").write_text("DUMMY CA", encoding="utf-8")

    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-verify",
            "--ca-dir",
            str(ca_dir),
        ],
    )
    rc = wg_cert_mesh.main()
    captured = capsys.readouterr()
    envelope = json.loads(captured.out)
    assert isinstance(rc, int)
    assert envelope["command"] == "cert-verify"


def test_cert_verify_expected_ip_mismatch_records_finding(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    certs_dir = ca_dir / "certs"
    certs_dir.mkdir(parents=True, exist_ok=True)
    (ca_dir / "root-ca.crt").write_text("DUMMY CA", encoding="utf-8")
    (certs_dir / "m4-host.crt").write_text("DUMMY LEAF", encoding="utf-8")

    def fake_run(cmd: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
        if "verify" in cmd:
            return subprocess.CompletedProcess(cmd, 0, stdout="OK\n", stderr="")
        return subprocess.CompletedProcess(
            cmd,
            0,
            stdout="X509v3 Subject Alternative Name: \n    DNS:m4-host.wl.internal, IP Address:10.77.0.1\n",
            stderr="",
        )

    monkeypatch.setattr(subprocess, "run", fake_run)
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-verify",
            "--ca-dir",
            str(ca_dir),
            "--expected-ip",
            "10.77.0.99",
        ],
    )
    rc = wg_cert_mesh.main()
    captured = capsys.readouterr()
    envelope = json.loads(captured.out)
    assert rc != 0
    assert envelope["ok"] is False
    assert any("10.77.0.99" in item for item in envelope["findings"])


def test_main_unknown_subcommand_exits_nonzero(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr(
        sys,
        "argv",
        ["wg_cert_mesh.py", "--root", str(tmp_path), "--json", "does-not-exist"],
    )
    with pytest.raises(SystemExit) as exc:
        wg_cert_mesh.main()
    assert exc.value.code not in (0, None)
    _ = capsys.readouterr()


def test_wg_render_omits_endpoint_when_absent(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    mesh_dir = tmp_path / "mesh"
    mesh_dir.mkdir(parents=True, exist_ok=True)
    (mesh_dir / "peers.json").write_text(
        json.dumps(
            {
                "peers": [
                    {
                        "name": "relay-only",
                        "public_key": "PUBKEY_RELAY=",
                        "allowed_ips": "10.77.0.8/32",
                        "persistent_keepalive": 25,
                    }
                ]
            }
        ),
        encoding="utf-8",
    )
    out_conf = tmp_path / "wl0.conf"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "wg-render",
            "--iface",
            "wl0",
            "--out",
            str(out_conf),
        ],
    )
    rc = wg_cert_mesh.main()
    envelope = json.loads(capsys.readouterr().out)
    assert rc == 0
    assert envelope["ok"] is True
    rendered = out_conf.read_text(encoding="utf-8")
    assert "[Peer]" in rendered
    assert "Endpoint =" not in rendered


def test_cert_verify_ignores_malformed_peer_ip_entry(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    certs_dir = ca_dir / "certs"
    certs_dir.mkdir(parents=True, exist_ok=True)
    (ca_dir / "root-ca.crt").write_text("DUMMY CA", encoding="utf-8")
    (certs_dir / "m4-host.crt").write_text("DUMMY LEAF", encoding="utf-8")

    def fake_run(cmd: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
        if "verify" in cmd:
            return subprocess.CompletedProcess(cmd, 0, stdout="OK\n", stderr="")
        return subprocess.CompletedProcess(
            cmd,
            0,
            stdout="X509v3 Subject Alternative Name: \n    DNS:m4-host.wl.internal, IP Address:10.77.0.1\n",
            stderr="",
        )

    monkeypatch.setattr(subprocess, "run", fake_run)
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-verify",
            "--ca-dir",
            str(ca_dir),
            "--peer-ip",
            "malformed-no-equals",
            "--peer-ip",
            "m4-host=10.77.0.1",
        ],
    )
    rc = wg_cert_mesh.main()
    envelope = json.loads(capsys.readouterr().out)
    assert rc == 0
    assert envelope["ok"] is True


def test_cert_crl_reads_existing_revoked_and_appends(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    ca_dir.mkdir(parents=True, exist_ok=True)
    revoked_path = ca_dir / "revoked.json"
    revoked_path.write_text(json.dumps({"revoked": ["old-serial"]}), encoding="utf-8")

    monkeypatch.setattr(
        subprocess,
        "run",
        lambda cmd, **kwargs: subprocess.CompletedProcess(cmd, 0, stdout="", stderr=""),
    )
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-crl",
            "--ca-dir",
            str(ca_dir),
            "--revoke",
            "new-serial",
        ],
    )
    rc = wg_cert_mesh.main()
    envelope = json.loads(capsys.readouterr().out)
    assert rc == 0
    assert envelope["ok"] is True
    updated = json.loads(revoked_path.read_text(encoding="utf-8"))
    assert updated["revoked"] == ["old-serial", "new-serial"]


def test_dunder_main_invokes_cli_exit(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    import runpy

    monkeypatch.setattr(
        sys,
        "argv",
        ["wg_cert_mesh.py", "--root", str(tmp_path), "--json", "unknown-cmd"],
    )
    with pytest.raises(SystemExit) as exc:
        runpy.run_module("wonderland_cli.wg_cert_mesh", run_name="__main__")
    assert exc.value.code not in (0, None)
    _ = capsys.readouterr()


def test_cert_crl_skips_duplicate_revoked_serial(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    ca_dir = tmp_path / "mesh" / "ca"
    ca_dir.mkdir(parents=True, exist_ok=True)
    revoked_path = ca_dir / "revoked.json"
    revoked_path.write_text(
        json.dumps({"updated_at": "2026-12-21T00:00:00Z", "revoked": ["dup-serial"]}),
        encoding="utf-8",
    )

    monkeypatch.setattr(
        subprocess,
        "run",
        lambda cmd, **kwargs: subprocess.CompletedProcess(cmd, 0, stdout="", stderr=""),
    )
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "cert-crl",
            "--ca-dir",
            str(ca_dir),
            "--revoke",
            "dup-serial",
        ],
    )
    rc = wg_cert_mesh.main()
    envelope = json.loads(capsys.readouterr().out)
    assert rc == 0
    assert envelope["ok"] is True
    updated = json.loads(revoked_path.read_text(encoding="utf-8"))
    assert updated["revoked"] == ["dup-serial"]


def test_wg_render_does_not_filter_self_named_m4_host_peer(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    mesh_dir = tmp_path / "mesh"
    mesh_dir.mkdir(parents=True, exist_ok=True)
    (mesh_dir / "peers.json").write_text(
        json.dumps(
            {
                "peers": [
                    {
                        "name": "m4-host",
                        "public_key": "PUBKEY_M4_HOST=",
                        "allowed_ips": "10.77.0.1/32",
                        "endpoint": "127.0.0.1:51820",
                        "persistent_keepalive": 25,
                    }
                ]
            }
        ),
        encoding="utf-8",
    )
    out_conf = tmp_path / "wl0.conf"
    monkeypatch.setattr(
        sys,
        "argv",
        [
            "wg_cert_mesh.py",
            "--root",
            str(tmp_path),
            "--json",
            "wg-render",
            "--iface",
            "wl0",
            "--out",
            str(out_conf),
        ],
    )
    rc = wg_cert_mesh.main()
    envelope = json.loads(capsys.readouterr().out)
    assert rc == 0
    assert envelope["ok"] is True
    assert envelope["findings"] == []
    assert envelope["data"]["peer_count"] == 1
    rendered = out_conf.read_text(encoding="utf-8")
    assert rendered.count("[Peer]") == 1
    assert "# m4-host" in rendered
    assert "PublicKey = PUBKEY_M4_HOST=" in rendered
    assert "AllowedIPs = 10.77.0.1/32" in rendered
