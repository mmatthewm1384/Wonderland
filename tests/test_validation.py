from pathlib import Path

from wonderland.validation.checks import CheckResult, HostValidator
from wonderland.validation.reporter import ValidationReporter
from wonderland.validation.suite import ValidationSuite


def test_check_binary_success(monkeypatch):
    """Verify that a binary present in PATH returns a passing result."""
    monkeypatch.setattr("shutil.which", lambda name: f"/usr/bin/{name}")
    result = HostValidator.check_binary("vfkit")
    assert result.passed is True
    assert "Found at" in result.message


def test_check_binary_missing(monkeypatch):
    """Verify that a missing binary returns a failing result."""
    monkeypatch.setattr("shutil.which", lambda name: None)
    result = HostValidator.check_binary("nonexistent-tool")
    assert result.passed is False
    assert "Missing binary" in result.message


def test_workspace_permissions_success(tmp_path):
    """Verify that a writable directory passes workspace validation."""
    result = HostValidator.check_workspace_permissions(tmp_path)
    assert result.passed is True
    assert "Workspace is writable" in result.message


def test_workspace_permissions_nonexistent():
    """Verify that a non-existent workspace path fails validation."""
    bad_path = Path("/tmp/does-not-exist-wonderland-test-path")
    result = HostValidator.check_workspace_permissions(bad_path)
    assert result.passed is False
    assert "does not exist" in result.message


def test_validation_reporter_json(tmp_path):
    """Verify that the validation reporter produces valid JSON audit reports."""
    suite = ValidationSuite(workspace_root=tmp_path)
    suite.results = [
        CheckResult(name="binary:python3", passed=True, message="Found"),
        CheckResult(name="podman:socket", passed=False, message="Missing socket"),
    ]
    reporter = ValidationReporter(suite)
    report_json = reporter.generate_report()

    import json

    data = json.loads(report_json)
    assert data["allPassed"] is False
    assert len(data["checks"]) == 2
    assert data["checks"][1]["name"] == "podman:socket"
