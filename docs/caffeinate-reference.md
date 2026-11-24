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
