---
title: macOS `caffeinate` Quick Reference
authority: Reference
status: draft
style: aura-visual-doc-v1
source: docs/visual/out/caffeinate-reference.svg
source_sha256: c1e66cf1b97a7c6d0b1ca7f2a6cc76b8a09c1ce01d43e27c7ca476b076fcb6dc
---

# macOS `caffeinate` Quick Reference
* **Concepts:** caffeine, awake, stay-up, keep-awake, battery, sleep

## Core Flags
* **`-d`**: Prevent the **display** from sleeping.
* **`-i`**: Prevent the system from **idle sleeping** (allows display to sleep while background processes like `vfkit`, `nerdctl`, or `gmake` continue running).
* **`-m`**: Prevent **disks** from idle sleeping (keeps external drives like `T7` or `SanDisk1TB` active).
* **`-s`**: Prevent the system from sleeping even if on **AC power** (ignores lid-close sleep when connected to power/external display).
* **`-u`**: Declare that a **user is active** (turns the display on if asleep and resets the idle timer).

## Common Execution Patterns
* **Wrap a command:** `caffeinate -dims gmake all`
* **Tie to an existing PID:** `caffeinate -w <PID>` (e.g., `caffeinate -dim -w $(pgrep vfkit)`)
* **Fixed duration (seconds):** `caffeinate -dims -t 7200`
* **Foreground (`Ctrl+C` to stop):** `caffeinate -dims`
* **Background (`pkill` to stop):** `caffeinate -dims &`

## Verification & Inspection
* **Check active power assertions:** `pmset -g assertions`


- [KNOWN] Bound to canonical AURA SVG visual artifact `docs/visual/out/caffeinate-reference.svg`.
