# Wonderland Local CLI Lookup & Operations Reference
* **Concepts:** help, commands, lookup, manual, reference, primitives, tools, cheat-sheet, wl, tree

## Root: `wl` (The Only Command You Need to Remember)
* **Concepts:** root, menu, router, wonderland, unified, single-command, start, tree
* **Open interactive root menu:** `wl`
* **Show the upward command tree:** `wl tree`
* **Climb straight to a feature from any word or description:** `wl <word or phrase>`

## Left Limb: Docs & Recall (`/Users/Wonderland/wonderland/docs/`)
* **Concepts:** search, find, discover, recall, thesaurus, command, docs, markdown, read, edit, index, grep
* **Concept & reverse-dictionary lookup:** `wl <word>` (wraps `wseek`)
* **Command drill-down picker:** `wl cmd` (wraps `wcmd`)
* **Read full markdown doc:** `wl doc [name]` (wraps `wdoc`)
* **Create or edit doc & rebuild index:** `wl edit <name>` (wraps `wdoc edit`)
* **Full-text search across all docs:** `wfind <keyword>`
* **Rebuild `docs/INDEX.md`:** `wl index` (wraps `windex`)
* **Audit governed docs front matter & schema:** `wl audit` (wraps `scripts/start-docs-chat.sh`)

## Right Limb: Encrypted Vault & Sync (`WonderlandShared` & `/Volumes`)
* **Concepts:** encrypted, encryption, storage, vault, eject, unmount, mount, sync, sync-all, pipeline, sha256, manifest, syncthing, backup, external
* **Full pipeline (mount -> sync -> verify SHA-256 -> external backup -> optional eject):** `wl sync-all [--dry-run] [--eject]` (wraps `wsync-all`)
* **Mount local encrypted vault (`WonderlandShared`):** `wl mount` (wraps `wmount`)
* **Sync docs + write `MANIFEST.sha256` + trigger Syncthing (`wonderland-shared-docs`):** `wl sync` (wraps `wdoc-sync`)
* **Mirror docs to external `/Volumes/T7` if attached (no-op if unplugged):** `wl backup` (wraps `wbackup-ext`)
* **Eject local encrypted vault (`WonderlandShared`):** `wl eject` (wraps `weject`)
