# ==============================================================================
# WONDERLAND PLATFORM — Crystal Integrity Test & Fixtures
# Located at: tests/test_crystal_integrity.py
# ==============================================================================

import hashlib
import json
import os
import pathlib
import subprocess

import pytest


@pytest.fixture
def mock_crystal_target(tmp_path):
    """
    Sets up a temporary mock Crystal target with valid test files
    and a cryptographic JSON manifest.
    """
    crystals_base = tmp_path / "crystals"
    crystal_id = "test-crystal-fixture"
    target_dir = crystals_base / crystal_id
    target_dir.mkdir(parents=True, exist_ok=True)

    # 1. Create test payload files
    file1 = target_dir / "app.py"
    file1.write_text("print('Hello Wonderland Spark Execution')")

    file2 = target_dir / "config.json"
    file2.write_text('{"environment": "testing", "secure": true}')

    # 2. Compute SHA-256 digests dynamically
    def get_sha256(file_path):
        sha = hashlib.sha256()
        with open(file_path, "rb") as f:
            while chunk := f.read(8192):
                sha.update(chunk)
        return sha.hexdigest()

    artifacts = [
        {"path": "app.py", "sha256": get_sha256(file1), "size": file1.stat().st_size},
        {"path": "config.json", "sha256": get_sha256(file2), "size": file2.stat().st_size},
    ]

    # 3. Construct valid manifest
    manifest = {
        "crystal_id": crystal_id,
        "spark_id": "spark-mock-01",
        "committed_at": "2026-11-15T14:30:00Z",
        "artifacts": artifacts,
    }

    manifest_path = target_dir / "crystal_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2))

    return {"crystal_id": crystal_id, "crystals_base": crystals_base, "target_dir": target_dir}


def test_verify_crystal_with_mock_fixture(mock_crystal_target):
    """
    Executes verify_crystal.sh using the temporary mock fixture
    and asserts successful cryptographic verification.
    """
    workspace_root = pathlib.Path(__file__).resolve().parent.parent
    script_path = workspace_root / "forge" / "crystals" / "verify_crystal.sh"

    assert script_path.is_file(), f"Verification script not found at {script_path}"

    # Inject CRYSTALS_BASE environment variable to point to pytest tmp_path
    env = os.environ.copy()
    env["CRYSTALS_BASE"] = str(mock_crystal_target["crystals_base"])

    # Run verification script
    result = subprocess.run(
        [str(script_path), mock_crystal_target["crystal_id"]],
        env=env,
        capture_output=True,
        text=True,
    )

    # Assertions
    assert result.returncode == 0, (
        f"Verification failed.\nSTDOUT:\n{result.stdout}\nSTDERR:\n{result.stderr}"
    )
    assert "[SUCCESS]" in result.stdout
    assert "integrity verified successfully" in result.stdout


def test_verify_crystal_corruption_detection(mock_crystal_target):
    """
    Corrupts a file in the mock Crystal fixture after manifest generation
    and asserts that the verification script detects the hash mismatch and fails.
    """
    workspace_root = pathlib.Path(__file__).resolve().parent.parent
    script_path = workspace_root / "forge" / "crystals" / "verify_crystal.sh"

    # Tamper with app.py by overwriting its content without updating the manifest
    corrupted_file = mock_crystal_target["target_dir"] / "app.py"
    corrupted_file.write_text("print('TAMPERED WONDERLAND PAYLOAD')")

    # Inject CRYSTALS_BASE environment variable
    env = os.environ.copy()
    env["CRYSTALS_BASE"] = str(mock_crystal_target["crystals_base"])

    # Run verification script
    result = subprocess.run(
        [str(script_path), mock_crystal_target["crystal_id"]],
        env=env,
        capture_output=True,
        text=True,
    )

    # Assertions: Expect failure (exit code 1) due to hash mismatch
    assert result.returncode == 1, (
        f"Expected verification to fail on corrupted crystal, but exit code was 0.\n"
        f"STDOUT:\n{result.stdout}"
    )
    assert "[FAIL]" in result.stdout
    assert "Hash mismatch!" in result.stdout
    assert "Integrity verification failed!" in result.stdout


def test_verify_crystal_missing_file_detection(mock_crystal_target):
    """
    Deletes a file listed in the manifest and asserts that verify_crystal.sh
    detects the missing file, logs [FAIL], and exits with error code 1.
    """
    workspace_root = pathlib.Path(__file__).resolve().parent.parent
    script_path = workspace_root / "wonderland" / "forge" / "crystals" / "verify_crystal.sh"

    # Delete config.json which is registered in the manifest
    missing_file = mock_crystal_target["target_dir"] / "config.json"
    if missing_file.exists():
        missing_file.unlink()

    # Inject CRYSTALS_BASE environment variable
    env = os.environ.copy()
    env["CRYSTALS_BASE"] = str(mock_crystal_target["crystals_base"])

    # Run verification script
    result = subprocess.run(
        [str(script_path), mock_crystal_target["crystal_id"]],
        env=env,
        capture_output=True,
        text=True,
    )

    # Assertions: Expect failure (exit code 1) due to missing file
    assert result.returncode == 1, (
        f"Expected verification to fail due to missing file, but exit code was 0.\n"
        f"STDOUT:\n{result.stdout}"
    )
    assert "[FAIL]" in result.stdout
    assert "File missing from disk." in result.stdout
    assert "Integrity verification failed!" in result.stdout
