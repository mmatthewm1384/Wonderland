---
title: Wonderland macOS Configuration Profiles
authority: Reference
status: draft
style: aura-visual-doc-v1
source: docs/visual/out/mobileconfig-profiles.svg
source_sha256: 82d69f2ce079a2b979c932ac8b846f21840bc601faeca2558f848817e8908aab
---

# Wonderland macOS Configuration Profiles
* **Concepts:** mobileconfig, profile, mdm, configuration, apple, ios, macos, silent, spun, lockdown, restriction, payload

## 1. SilentProfile (`SilentProfile.mobileconfig`)
* **Location:** `/Users/Wonderland/wonderland/SilentProfile.mobileconfig`
* **Identifier:** `com.wonderland.silentprofile`
* **Purpose:** Enforces operational silence, disables telemetry/analytics, mutes UI audio/chimes, enforces immediate screen lock, and enables firewall stealth mode while keeping Tailscale and Syncthing handshakes open.

### Validation & Installation
* **Validate:** `plutil -lint /Users/Wonderland/wonderland/SilentProfile.mobileconfig`
* **Open:** `open /Users/Wonderland/wonderland/SilentProfile.mobileconfig`
* Install via **System Settings -> Privacy & Security -> Profiles**.

---

## 2. SpunProfile (`SpunProfile.mobileconfig`)
* **Location:** `/Users/Wonderland/wonderland/SpunProfile.mobileconfig`
* **Identifier:** `com.wonderland.spunprofile`
* **Purpose:** Zero-sleep energy timers (AC and battery), removes content/media filters, disables screensaver lockouts and window animations, hides Spotlight menu indexing overhead, and maintains firewall stealth mode.

### Validation & Installation
* **Validate:** `plutil -lint /Users/Wonderland/wonderland/SpunProfile.mobileconfig`
* **Open:** `open /Users/Wonderland/wonderland/SpunProfile.mobileconfig`
* Install via **System Settings -> Privacy & Security -> Profiles**.

### Pairing with Kernel Power Assertion
* Run alongside `caffeinate` to prevent macOS from overriding zero-sleep settings during heavy local workloads: `caffeinate -dims &`


- [KNOWN] Bound to canonical AURA SVG visual artifact `docs/visual/out/mobileconfig-profiles.svg`.
