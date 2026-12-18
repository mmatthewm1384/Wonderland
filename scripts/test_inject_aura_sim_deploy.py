#!/usr/bin/env python3
"""Unit tests for scripts/inject_aura_sim_deploy.py."""

from __future__ import annotations

import io
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPT_PATH = REPO_ROOT / "scripts" / "inject_aura_sim_deploy.py"

if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from scripts import inject_aura_sim_deploy as injector  # noqa: E402


class TestInjectAuraSimDeploy(unittest.TestCase):
    def test_splice_block_idempotent_on_empty_and_existing(self) -> None:
        once = injector.splice_block("", injector.FUNCTION_BLOCK)
        twice = injector.splice_block(once, injector.FUNCTION_BLOCK)

        self.assertIn(injector.START_MARKER, once)
        self.assertIn(injector.END_MARKER, once)
        self.assertEqual(once, twice)

        existing = "# header comment\nexport AURA_SIM_UDID='TEST'\n"
        injected = injector.splice_block(existing, injector.FUNCTION_BLOCK)
        re_injected = injector.splice_block(injected, injector.FUNCTION_BLOCK)
        self.assertTrue(injected.startswith(existing))
        self.assertEqual(injected, re_injected)

    def test_splice_block_replaces_existing_managed_block(self) -> None:
        stale_block = (
            f"{injector.START_MARKER}\n"
            "aura_sim_deploy() { return 99; }\n"
            f"{injector.END_MARKER}\n"
        )
        original = f"before\n{stale_block}after\n"
        updated = injector.splice_block(original, injector.FUNCTION_BLOCK)

        self.assertIn("before\n", updated)
        self.assertIn("\nafter\n", updated)
        self.assertNotIn("return 99", updated)
        self.assertEqual(updated.count(injector.START_MARKER), 1)
        self.assertEqual(updated.count(injector.END_MARKER), 1)

    def test_splice_block_marker_mismatch_raises(self) -> None:
        only_start = f"prefix\n{injector.START_MARKER}\naura_sim_deploy() {{}}\n"
        only_end = f"aura_sim_deploy() {{}}\n{injector.END_MARKER}\nsuffix\n"

        for content in (only_start, only_end):
            with self.subTest(content=content[:30]):
                with self.assertRaises(ValueError):
                    injector.splice_block(content, injector.FUNCTION_BLOCK)

    def _run_main(self, argv: list[str]) -> tuple[int, str, str]:
        stdout = io.StringIO()
        stderr = io.StringIO()
        with (
            mock.patch.object(injector, "validate_zsh_syntax"),
            mock.patch.object(sys, "argv", ["inject_aura_sim_deploy.py", *argv]),
            redirect_stdout(stdout),
            redirect_stderr(stderr),
        ):
            rc = injector.main()
        return rc, stdout.getvalue(), stderr.getvalue()

    def test_check_exit_codes_and_apply_backup(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "wl.zsh"
            target.write_text("# initial\n", encoding="utf-8")

            # Out of sync -> exit 1, file untouched
            rc, _, err = self._run_main(["--target", str(target), "--check"])
            self.assertEqual(rc, 1)
            self.assertIn("Out of sync", err)
            self.assertEqual(target.read_text(encoding="utf-8"), "# initial\n")

            # Invalid combination -> exit 2
            rc, _, _ = self._run_main(["--target", str(target), "--check", "--apply"])
            self.assertEqual(rc, 2)

            # Apply with backup -> exit 0, .bak created
            rc, out, _ = self._run_main(["--target", str(target), "--apply"])
            self.assertEqual(rc, 0)
            self.assertIn("Backup written:", out)
            backups = list(Path(tmp).glob("wl.zsh.*.bak"))
            self.assertEqual(len(backups), 1)

            # In sync -> exit 0
            rc, out, _ = self._run_main(["--target", str(target), "--check"])
            self.assertEqual(rc, 0)
            self.assertIn("In sync:", out)

            # Second apply with --no-backup -> exit 0, no new backup
            rc, out, _ = self._run_main(["--target", str(target), "--apply", "--no-backup"])
            self.assertEqual(rc, 0)
            self.assertIn("In sync:", out)
            self.assertEqual(len(list(Path(tmp).glob("wl.zsh.*.bak"))), 1)

    def test_subprocess_check_against_real_zsh_validator(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "wl.zsh"
            target.write_text("", encoding="utf-8")

            proc_check = subprocess.run(
                [sys.executable, str(SCRIPT_PATH), "--target", str(target), "--check"],
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc_check.returncode, 1)

            proc_apply = subprocess.run(
                [sys.executable, str(SCRIPT_PATH), "--target", str(target), "--apply", "--no-backup"],
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc_apply.returncode, 0, proc_apply.stderr)

            proc_recheck = subprocess.run(
                [sys.executable, str(SCRIPT_PATH), "--target", str(target), "--check"],
                capture_output=True,
                text=True,
            )
            self.assertEqual(proc_recheck.returncode, 0, proc_recheck.stderr)


if __name__ == "__main__":
    unittest.main()
