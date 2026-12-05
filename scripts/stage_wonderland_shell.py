#!/usr/bin/env python3
import argparse
import re
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

DEFAULT_STAGE_DIR = Path("/Users/wonderland/Wonderland/.stage")
DEFAULT_STAGE_FILE = DEFAULT_STAGE_DIR / "wonderland_shell_block.zsh"
DEFAULT_ZSHRC = Path("/Users/wonderland/.zshrc")

START_MARKER = "# === WONDERLAND SHELL PIPELINE START ==="
END_MARKER = "# === WONDERLAND SHELL PIPELINE END ==="

SHELL_PAYLOAD = r"""# === WONDERLAND SHELL PIPELINE START ===
export WONDERLAND_ROOT="/Users/wonderland/Wonderland"
export WONDERLAND_DRIVE_DIR="/Users/wonderland/Library/CloudStorage/GoogleDrive-matthewm1384@gmail.com/My Drive/Wonderland"

wcopy() {
    local -a target_files=()
    local line_range=""
    local stdin_input=""

    if [[ ! -t 0 ]]; then
        stdin_input=$(cat)
        printf '%s' "$stdin_input" | pbcopy
        print -r -- "[wcopy] Copied stdin to clipboard (raw pipe)."
        return 0
    fi

    if [[ $# -eq 0 ]]; then
        print -u2 -- "[wcopy] Error: No input file specified."
        return 1
    fi

    local -a args=("$@")
    local -i idx=1
    while (( idx <= ${#args[@]} )); do
        local arg="${args[$idx]}"
        if [[ "$arg" =~ ^[0-9]+:[0-9]*$ ]] || [[ "$arg" =~ ^:[0-9]+$ ]]; then
            line_range="$arg"
        elif [[ "$arg" =~ ^[0-9]+$ ]] && (( idx + 1 <= ${#args[@]} )) && [[ "${args[$((idx + 1))]}" =~ ^[0-9]+$ ]]; then
            line_range="${arg}:${args[$((idx + 1))]}"
            idx=$((idx + 1))
        else
            local resolved=""
            if [[ -f "$PWD/$arg" ]]; then
                resolved="$PWD/$arg"
            elif [[ -f "$arg" ]]; then
                resolved="$arg"
            elif [[ -f "$WONDERLAND_ROOT/$arg" ]]; then
                resolved="$WONDERLAND_ROOT/$arg"
            elif [[ -f "$WONDERLAND_ROOT/.backups/$arg" ]]; then
                resolved="$WONDERLAND_ROOT/.backups/$arg"
            fi

            if [[ -n "$resolved" ]]; then
                target_files+=("$resolved")
            else
                print -u2 -- "[wcopy] Warning: File not found: $arg"
            fi
        fi
        idx=$((idx + 1))
    done

    if [[ ${#target_files[@]} -eq 0 ]]; then
        print -u2 -- "[wcopy] Error: Valid files could not be resolved."
        return 1
    fi

    if [[ -n "$line_range" && ${#target_files[@]} -gt 1 ]]; then
        print -u2 -- "[wcopy] Error: Line range ($line_range) can only be applied to a single file."
        return 1
    fi

    local output_buffer=""
    for file_path in "${target_files[@]}"; do
        local fname canon_path content=""
        fname=$(basename "$file_path")
        canon_path=$(realpath "$file_path")

        if [[ -n "$line_range" ]]; then
            local start end
            start=$(echo "$line_range" | cut -d':' -f1)
            end=$(echo "$line_range" | cut -d':' -f2)
            [[ -z "$start" ]] && start=1
            if [[ -z "$end" ]]; then
                content=$(sed -n "${start},\$p" "$canon_path")
            else
                content=$(sed -n "${start},${end}p" "$canon_path")
            fi
        else
            content=$(cat "$canon_path")
        fi

        output_buffer+="${fname}  ${canon_path}\n---\n${content}\n\n"
    done

    printf '%b' "$output_buffer" | awk '{lines[NR]=$0} END {while(NR>0 && lines[NR]=="") NR--; for(i=1;i<=NR;i++) print lines[i]}' | pbcopy
    print -r -- "[wcopy] Copied ${#target_files[@]} file(s) with canonical headers to clipboard."
}

_wcopy() {
    local -a template_files line_templates
    local expl

    template_files=(${(@f)"$(find . -maxdepth 3 -type f \
        ! -path '*/.*' \
        ! -path '*/node_modules/*' \
        ! -path '*/target/*' \
        ! -name '*.png' ! -name '*.jpg' ! -name '*.pyc' ! -name '*.zip' 2>/dev/null)"})
    line_templates=('1:' '1:50' '1:100' '50:' '100:')

    _arguments -s -S '*:file or range:->args'
    case "$state" in
        args)
            _wanted files expl 'Clean Text Candidates' _multi_parts / template_files
            _wanted lines expl 'Line Range Templates' compadd -a line_templates
            ;;
    esac
}

compdef _wcopy wcopy

wl-drive-pull() {
    local -i dry_run=0
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run)
                dry_run=1
                ;;
            *)
                print -u2 -- "[wl-drive-pull] Unknown option: $arg"
                return 2
                ;;
        esac
    done

    local stage_dir="$WONDERLAND_ROOT/.stage"
    if (( dry_run )); then
        print -r -- "[wl-drive-pull] DRY-RUN mode enabled (no writes or process kills)."
    else
        mkdir -p "$stage_dir" || return 1
    fi

    local -a rsync_opts=(-av --progress)
    local -a rclone_opts=(--fast-list --transfers 4 --checkers 8)
    if (( dry_run )); then
        rsync_opts+=(--dry-run)
        rclone_opts+=(--dry-run)
    fi

    if [[ -d "$WONDERLAND_DRIVE_DIR/Inbox" ]]; then
        print -r -- "[wl-drive-pull] Pulling from CloudStorage mount..."
        rsync "${rsync_opts[@]}" "$WONDERLAND_DRIVE_DIR/Inbox/" "$stage_dir/" || return 1
    else
        print -r -- "[wl-drive-pull] CloudStorage unavailable; running daemonless rclone copy..."
        rclone copy "${rclone_opts[@]}" "gdrive:Wonderland/Inbox" "$stage_dir/" || return 1
        if pgrep -fl "rclone mount" >/dev/null 2>&1; then
            if (( dry_run )); then
                print -r -- "[wl-drive-pull] DRY-RUN: Lingering rclone mount detected (would terminate in live mode)."
            else
                print -u2 -- "[wl-drive-pull] WARNING: Terminating lingering rclone mount..."
                pkill -f "rclone mount"
            fi
        fi
    fi

    if [[ -d "$stage_dir" ]]; then
        ls -la "$stage_dir"
    fi
}

wl-stage-apply() {
    local -i dry_run=0
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run)
                dry_run=1
                ;;
            *)
                print -u2 -- "[wl-stage-apply] Unknown option: $arg"
                return 2
                ;;
        esac
    done

    local stage_dir="$WONDERLAND_ROOT/.stage"
    local target_dir="$WONDERLAND_ROOT/Inbox"

    if [[ ! -d "$stage_dir" ]] || [[ -z "$(ls -A "$stage_dir" 2>/dev/null)" ]]; then
        print -r -- "[wl-stage-apply] No files found in staging directory: $stage_dir"
        return 0
    fi

    if (( dry_run )); then
        print -r -- "[wl-stage-apply] DRY-RUN mode enabled (no source removal or directory deletion)."
        rsync -avn "$stage_dir/" "$target_dir/" || return 1
        return 0
    fi

    mkdir -p "$target_dir" || return 1
    rsync -av --remove-source-files "$stage_dir/" "$target_dir/" || return 1
    find "$stage_dir" -mindepth 1 -type d -empty -delete
    print -r -- "[wl-stage-apply] Promotion complete."
}
# === WONDERLAND SHELL PIPELINE END ==="""


def check_zsh_syntax(path: Path) -> subprocess.CompletedProcess:
    return subprocess.run(["zsh", "-n", str(path)], capture_output=True, text=True)


def splice_block(existing: str, block: str) -> str:
    pattern = re.compile(re.escape(START_MARKER) + r".*?" + re.escape(END_MARKER), re.DOTALL)
    matches = list(pattern.finditer(existing))
    if len(matches) > 1:
        raise RuntimeError(f"Found {len(matches)} existing {START_MARKER} blocks; aborting splice.")
    if len(matches) == 1:
        return existing[: matches[0].start()] + block + existing[matches[0].end() :]
    sep = "" if existing.endswith("\n") or not existing else "\n"
    if existing and not existing.endswith("\n\n"):
        sep += "\n" if not existing.endswith("\n") else ""
    return existing + sep + block + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Stage and optionally apply Wonderland shell helpers.")
    parser.add_argument("--stage-file", type=Path, default=DEFAULT_STAGE_FILE)
    parser.add_argument("--zshrc", type=Path, default=DEFAULT_ZSHRC)
    parser.add_argument("--apply", action="store_true", help="Snapshot and splice into --zshrc after validation.")
    args = parser.parse_args()

    args.stage_file.parent.mkdir(parents=True, exist_ok=True)
    args.stage_file.write_text(SHELL_PAYLOAD.strip() + "\n", encoding="utf-8")
    print(f"[STAGE] Wrote staged block to {args.stage_file}")

    stage_check = check_zsh_syntax(args.stage_file)
    if stage_check.returncode != 0:
        print(f"[FAIL] Staged syntax error:\n{stage_check.stderr}", file=sys.stderr)
        return stage_check.returncode
    print(f"[PASS] Staged file valid: {args.stage_file}")

    if not args.apply:
        print("[DRY-RUN] .zshrc untouched. Pass --apply to promote.")
        return 0

    if not args.zshrc.exists():
        print(f"[ERROR] Missing target {args.zshrc}", file=sys.stderr)
        return 1

    original = args.zshrc.read_text(encoding="utf-8")
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    backup_path = args.zshrc.with_name(f"{args.zshrc.name}.bak.{stamp}")
    shutil.copy2(args.zshrc, backup_path)
    print(f"[BACKUP] Created {backup_path}")

    try:
        updated = splice_block(original, SHELL_PAYLOAD.strip())
    except RuntimeError as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 1

    args.zshrc.write_text(updated, encoding="utf-8")
    zshrc_check = check_zsh_syntax(args.zshrc)
    if zshrc_check.returncode != 0:
        print(f"[FAIL] .zshrc syntax error; rolling back:\n{zshrc_check.stderr}", file=sys.stderr)
        shutil.copy2(backup_path, args.zshrc)
        return zshrc_check.returncode

    print(f"[PASS] Applied and verified {args.zshrc}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
