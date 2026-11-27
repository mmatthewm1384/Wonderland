#!/bin/bash
TARGET="/Volumes/WonderlandRuntime"
SOURCE="/Volumes/T7_VAULT_HOT"

if [ -d "$SOURCE" ]; then
    if [ -d "$TARGET" ] && [ ! -L "$TARGET" ]; then
        echo "[-] Error: $TARGET exists and is a directory. Please remove it with sudo."
        exit 1
    fi
    ln -sfn "$SOURCE" "$TARGET"
    echo "[+] Successfully linked $TARGET -> $SOURCE"
else
    echo "[-] T7_VAULT_HOT not mounted yet."
fi
