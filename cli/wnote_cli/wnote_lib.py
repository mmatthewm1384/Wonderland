#!/usr/bin/env python3
"""Backend helpers for Wonderland Notes (wnote)."""

import calendar
import re
import sys
from datetime import date
from pathlib import Path


def cmd_prune(notes_dir: Path, daily_file: Path, subcmd: str) -> None:
    """Remove note files with zero `- ` entries (sparing today's file on capture)."""
    for f in notes_dir.glob("*.md"):
        if subcmd == "" and f.resolve() == daily_file.resolve():
            continue
        try:
            txt = f.read_text(encoding="utf-8")
        except OSError:
            continue
        if not any(line.lstrip().startswith("- ") for line in txt.splitlines()):
            try:
                f.unlink()
            except OSError:
                pass


def cmd_stream(notes_dir: Path) -> None:
    """Emit TSV rows (`filepath:lineno\tformatted_label`) sorted newest-first."""
    today = date.today()
    rows = []

    for f in sorted(notes_dir.glob("*.md")):
        m_date = re.match(r"^(\d{4}-\d{2}-\d{2})", f.name)
        if m_date:
            file_date = m_date.group(1)
            try:
                y, mo, da = map(int, file_date.split("-"))
                d_obj = date(y, mo, da)
                delta_days = max(0, (today - d_obj).days)
                weeks = delta_days // 7
                if delta_days == 0:
                    age_lbl = "today"
                elif weeks == 0:
                    age_lbl = "this-week"
                else:
                    age_lbl = f"{weeks}w-ago"
                mo_short = calendar.month_abbr[d_obj.month]
                ym_lbl = f"{y}-{mo:02d}"
                tag = f"[{age_lbl} | {mo_short} | {ym_lbl}]"
            except ValueError:
                tag = "[date]"
        else:
            file_date = "unknown-date"
            tag = "[date]"

        lines = f.read_text(encoding="utf-8").splitlines()
        for idx, line in enumerate(lines, start=1):
            if line.startswith("- "):
                rows.append((file_date, idx, str(f), f"{file_date} {tag} │ {line}"))

    rows.sort(key=lambda r: (r[0], -r[1]), reverse=True)
    for _, idx, fpath, label in rows:
        sys.stdout.write(f"{fpath}:{idx}\t{label}\n")


def cmd_delete(target_file: Path, target_ln: int) -> None:
    """Delete an entry and its indented continuation lines; unlink file if empty."""
    lines = target_file.read_text(encoding="utf-8").splitlines(keepends=True)
    idx = target_ln - 1
    if 0 <= idx < len(lines):
        end = idx + 1
        while end < len(lines) and (lines[end].startswith("  ") or not lines[end].strip()):
            end += 1
        del lines[idx:end]
        remaining = "".join(lines)
        if not any(ln.lstrip().startswith("- ") for ln in remaining.splitlines()):
            target_file.unlink(missing_ok=True)
        else:
            target_file.write_text(remaining, encoding="utf-8")


def cmd_extract(target_file: Path, target_ln: int, out_file: Path) -> None:
    """Extract an entry's body (stripping timestamp & 2-space indent) for editing."""
    lines = target_file.read_text(encoding="utf-8").splitlines()
    idx = max(0, min(target_ln - 1, len(lines) - 1))
    end = idx + 1
    while end < len(lines) and lines[end].startswith("  "):
        end += 1

    block = lines[idx:end]
    first = re.sub(r"^-\s+(?:\d{2}/\d{2}\s+)?\d{2}:\d{2}\s+[—-]\s*", "", block[0]).strip()
    rest = [b[2:] if b.startswith("  ") else b for b in block[1:]]
    out_lines = [first] + rest
    out_file.write_text("\n".join(out_lines).rstrip() + "\n", encoding="utf-8")


def _format_entry_block(raw_text: str, ts: str) -> list[str]:
    e_lines = raw_text.splitlines()
    first_body = e_lines[0].strip()
    if first_body.startswith("- "):
        first_body = first_body[2:].strip()

    block = [f"- {ts} — {first_body}\n"]
    has_extra = False
    for extra in e_lines[1:]:
        if extra.strip():
            has_extra = True
            block.append(f"  {extra.strip()}\n")
    if has_extra:
        block.append("\n")
    return block


def cmd_move_edit(
    orig_file: Path, target_ln: int, edit_file: Path, daily_file: Path, new_ts: str
) -> None:
    """Append edited note to today's file first, then remove original entry."""
    edited_text = edit_file.read_text(encoding="utf-8").strip()
    if not edited_text:
        return

    block = _format_entry_block(edited_text, new_ts)
    with daily_file.open("a", encoding="utf-8") as f:
        f.writelines(block)

    lines = orig_file.read_text(encoding="utf-8").splitlines(keepends=True)
    idx = max(0, min(target_ln - 1, len(lines) - 1))
    end = idx + 1
    while end < len(lines) and (lines[end].startswith("  ") or not lines[end].strip()):
        end += 1
    del lines[idx:end]
    remaining = "".join(lines)
    if orig_file.resolve() != daily_file.resolve() and not any(
        line_item.lstrip().startswith("- ") for line_item in remaining.splitlines()
    ):
        orig_file.unlink(missing_ok=True)
    else:
        orig_file.write_text(remaining, encoding="utf-8")


def cmd_append(tmp_file: Path, daily_file: Path, ts: str) -> None:
    """Format and append a newly captured note to today's daily file."""
    text = tmp_file.read_text(encoding="utf-8").strip()
    if not text:
        print("0")
        return

    block = _format_entry_block(text, ts)
    with daily_file.open("a", encoding="utf-8") as f:
        f.writelines(block)
    print("1")


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(1)
    action = sys.argv[1]
    if action == "prune":
        cmd_prune(Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4] if len(sys.argv) > 4 else "")
    elif action == "stream":
        cmd_stream(Path(sys.argv[2]))
    elif action == "delete":
        cmd_delete(Path(sys.argv[2]), int(sys.argv[3]))
    elif action == "extract":
        cmd_extract(Path(sys.argv[2]), int(sys.argv[3]), Path(sys.argv[4]))
    elif action == "move_edit":
        cmd_move_edit(
            Path(sys.argv[2]),
            int(sys.argv[3]),
            Path(sys.argv[4]),
            Path(sys.argv[5]),
            sys.argv[6],
        )
    elif action == "append":
        cmd_append(Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4])
    else:
        sys.stderr.write(f"Unknown wnote_lib action: {action}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
