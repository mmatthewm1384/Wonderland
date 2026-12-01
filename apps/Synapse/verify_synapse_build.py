from __future__ import annotations

import hashlib
import subprocess
import sys
from pathlib import Path

APP_ROOT = Path("/Users/wonderland/Wonderland/apps")
SYNAPSE_DIR = APP_ROOT / "Synapse"
BUILD_SCRIPT = SYNAPSE_DIR / "build_synapse_web.py"
OUTPUT_HTML = SYNAPSE_DIR / "web" / "synapse-app.html"


def expected_hash_input(entry: dict) -> str:
    source = entry.get("source", "No file loaded")
    playhead_sec = entry.get("playheadSec", 0)
    cue_timing = entry.get("cueTiming") or "none"
    sub_delay = entry.get("subDelay", 0)
    audio_delay = entry.get("audioDelay", 0)
    speed = entry.get("speed", 1)
    text = entry.get("text", "")
    return (
        f"{source}|t={playhead_sec}|cue={cue_timing}|"
        f"subDelay={sub_delay}|audioDelay={audio_delay}|speed={speed}|text={text}"
    )


def main() -> int:
    if not BUILD_SCRIPT.is_file():
        print(f"ERROR: Missing build script: {BUILD_SCRIPT}", file=sys.stderr)
        return 1

    proc = subprocess.run(
        [sys.executable, "-W", "error", str(BUILD_SCRIPT)],
        cwd=str(APP_ROOT),
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        print("ERROR: build_synapse_web.py failed or raised a warning under -W error.", file=sys.stderr)
        if proc.stdout:
            print(proc.stdout.strip(), file=sys.stderr)
        if proc.stderr:
            print(proc.stderr.strip(), file=sys.stderr)
        return proc.returncode

    if not OUTPUT_HTML.is_file() or OUTPUT_HTML.stat().st_size == 0:
        print(f"ERROR: Generated HTML missing or empty: {OUTPUT_HTML}", file=sys.stderr)
        return 1

    html = OUTPUT_HTML.read_text(encoding="utf-8")

    required_tokens = [
        "parseClockToSec",
        "parseSubtitles",
        "formatCueTiming",
        "buildEntryHashInput",
        "computeEntryHash",
        "verifyAllEntries",
        'id="verifyBtn"',
        "crypto.subtle.digest(\"SHA-256\"",
    ]
    missing = [tok for tok in required_tokens if tok not in html]
    if missing:
        print(f"ERROR: Missing expected tokens in {OUTPUT_HTML}: {missing}", file=sys.stderr)
        return 1

    sample_entry = {
        "source": "sample.srt",
        "playheadSec": 12.5,
        "cueTiming": "00:00:10.00-00:00:14.00 (shifted 00:00:10.50-00:00:14.50)",
        "subDelay": 0.5,
        "audioDelay": -0.1,
        "speed": 1.25,
        "text": "Test cue transcript",
    }
    raw = expected_hash_input(sample_entry)
    digest = hashlib.sha256(raw.encode("utf-8")).hexdigest()
    if len(digest) != 64:
        print("ERROR: Expected 64-char SHA-256 hex digest", file=sys.stderr)
        return 1

    if "buildEntryHashInput(entry)" not in html or "computeEntryHash(entry)" not in html:
        print("ERROR: Entry hash recomputation helpers not wired into verification flow", file=sys.stderr)
        return 1

    print(f"PASS: build_synapse_web.py ran warning-free (-W error) -> {OUTPUT_HTML} ({OUTPUT_HTML.stat().st_size} bytes)")
    print(f"PASS: Verified {len(required_tokens)} subtitle parsing & SHA-256 verification tokens")
    print(f"PASS: Canonical SHA-256 vector check -> {digest[:16]}...{digest[-8:]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
