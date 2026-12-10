#!/usr/bin/env python3
import argparse
import hashlib
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

APP_ROOT = Path("/Users/wonderland/Wonderland/apps/aura-player")
VAULT_PATH = APP_ROOT / "Sources/Storage/AudioVaultManager.swift"
VALIDATOR_PATH = APP_ROOT / "Sources/Audio/AuraSidecarV15Validator.swift"
PBXPROJ_PATH = APP_ROOT / "AuraPlayer.xcodeproj/project.pbxproj"
BACKUP_DIR = Path("/Users/wonderland/Wonderland/.backups/aura-player")

START_MARKER = "// --- AURA_SIDECAR_V15_WIRING_START ---"
END_MARKER = "// --- AURA_SIDECAR_V15_WIRING_END ---"


def stable_hex_id(seed: str) -> str:
    return hashlib.sha256(seed.encode("utf-8")).hexdigest()[:24].upper()


def make_backup(path: Path, ts: str) -> Path:
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    bak = BACKUP_DIR / f"{path.name}.bak.{ts}"
    shutil.copy2(path, bak)
    return bak


def rollback_latest(dry_run: bool) -> int:
    if not BACKUP_DIR.exists():
        print(f"No backup directory found at {BACKUP_DIR}", file=sys.stderr)
        return 1

    restored = 0
    for target in (VAULT_PATH, PBXPROJ_PATH):
        matches = sorted(BACKUP_DIR.glob(f"{target.name}.bak.*"), reverse=True)
        if not matches:
            print(f"No backup found for {target.name}", file=sys.stderr)
            continue
        latest = matches[0]
        print(f"[{'DRY-RUN' if dry_run else 'ROLLBACK'}] {latest} -> {target}")
        if not dry_run:
            shutil.copy2(latest, target)
            restored += 1

    return 0 if restored > 0 else 1


def wire_vault_swift(content: str) -> tuple[str, bool]:
    if START_MARKER in content and END_MARKER in content:
        return content, False

    helper_block = f"""
{START_MARKER}
private extension AudioVaultManager {{
    func validateSidecarIfPresent(for audioURL: URL) throws {{
        let sidecarURL = audioURL.deletingPathExtension().appendingPathExtension("json")
        guard FileManager.default.fileExists(atPath: sidecarURL.path) else {{ return }}
        let validator = AuraSidecarV15Validator()
        _ = try validator.validate(audioURL: audioURL, sidecarURL: sidecarURL)
    }}
}}
{END_MARKER}
"""
    updated = content.rstrip() + "
" + helper_block
    return updated, True


def wire_pbxproj(content: str) -> tuple[str, bool]:
    filename = "AuraSidecarV15Validator.swift"
    if filename in content:
        return content, False

    build_file_uuid = stable_hex_id("AuraSidecarV15Validator.swift:build")
    file_ref_uuid = stable_hex_id("AuraSidecarV15Validator.swift:ref")
    updated = content

    build_entry = f"\t\t{build_file_uuid} /* {filename} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_ref_uuid} /* {filename} */; }};\n"
    bf_anchor = "/* Begin PBXBuildFile section */\n"
    if bf_anchor not in updated:
        raise RuntimeError("Missing PBXBuildFile section in project.pbxproj")
    updated = updated.replace(bf_anchor, bf_anchor + build_entry, 1)

    ref_entry = f"\t\t{file_ref_uuid} /* {filename} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {filename}; sourceTree = \"<group>\"; }};\n"
    fr_anchor = "/* Begin PBXFileReference section */\n"
    if fr_anchor not in updated:
        raise RuntimeError("Missing PBXFileReference section in project.pbxproj")
    updated = updated.replace(fr_anchor, fr_anchor + ref_entry, 1)

    child_line = f"\t\t\t\t{file_ref_uuid} /* {filename} */,\n"
    audio_group_match = re.search(r"(/\* Audio \*/\s*=\s*\{[^}]*children\s*=\s*\(\n)", updated)
    if audio_group_match:
        pos = audio_group_match.end()
        updated = updated[:pos] + child_line + updated[pos:]
    else:
        children_anchor = "children = (\n"
        idx = updated.find(children_anchor)
        if idx == -1:
            raise RuntimeError("Missing children block in project.pbxproj")
        insert_at = idx + len(children_anchor)
        updated = updated[:insert_at] + child_line + updated[insert_at:]

    source_entry = f"\t\t\t\t{build_file_uuid} /* {filename} in Sources */,\n"
    sources_phase_match = re.search(r"(/\* Sources \*/\s*=\s*\{[^}]*files\s*=\s*\(\n)", updated)
    if not sources_phase_match:
        raise RuntimeError("Missing /* Sources */ PBXSourcesBuildPhase in project.pbxproj")
    s_pos = sources_phase_match.end()
    updated = updated[:s_pos] + source_entry + updated[s_pos:]

    return updated, True


def verify_parse() -> int:
    for swift_file in (VALIDATOR_PATH, VAULT_PATH):
        if swift_file.exists():
            res = subprocess.run(["swiftc", "-parse", str(swift_file)], capture_output=True, text=True)
            if res.returncode != 0:
                print(f"swiftc -parse failed on {swift_file}:\n{res.stderr}", file=sys.stderr)
                return res.returncode
            print(f"PARSED OK: {swift_file}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Wire AuraSidecarV15Validator into AuraPlayer.")
    parser.add_argument("--dry-run", action="store_true", help="Preview changes without writing files.")
    parser.add_argument("--rollback", action="store_true", help="Restore latest backup from .backups/aura-player.")
    args = parser.parse_args()

    if args.rollback:
        return rollback_latest(args.dry_run)

    for required in (VAULT_PATH, VALIDATOR_PATH, PBXPROJ_PATH):
        if not required.exists():
            print(f"Missing required file: {required}", file=sys.stderr)
            return 1

    ts = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
    vault_orig = VAULT_PATH.read_text(encoding="utf-8")
    pbx_orig = PBXPROJ_PATH.read_text(encoding="utf-8")

    vault_new, vault_changed = wire_vault_swift(vault_orig)
    pbx_new, pbx_changed = wire_pbxproj(pbx_orig)

    if not vault_changed and not pbx_changed:
        print("Up-to-date: AudioVaultManager.swift and project.pbxproj already wired.")
        return verify_parse()

    if args.dry_run:
        print(f"[DRY-RUN] AudioVaultManager.swift would change: {vault_changed}")
        print(f"[DRY-RUN] project.pbxproj would change: {pbx_changed}")
        return 0

    if vault_changed:
        bak = make_backup(VAULT_PATH, ts)
        VAULT_PATH.write_text(vault_new, encoding="utf-8")
        print(f"Backed up AudioVaultManager.swift -> {bak} and updated.")

    if pbx_changed:
        bak = make_backup(PBXPROJ_PATH, ts)
        PBXPROJ_PATH.write_text(pbx_new, encoding="utf-8")
        print(f"Backed up project.pbxproj -> {bak} and updated.")

    return verify_parse()


if __name__ == "__main__":
    sys.exit(main())
