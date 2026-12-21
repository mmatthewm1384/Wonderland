from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path("/Users/wonderland/Wonderland")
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
