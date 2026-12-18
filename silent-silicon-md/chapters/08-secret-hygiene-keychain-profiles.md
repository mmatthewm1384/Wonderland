---
title: "Secret Hygiene, Keychain Isolation & Configuration Profiles"
chapter: 8
part: "Part VI: Boundaries, Federation & Ergonomics"
status: revising
target_words: 2500
word_count: 2072
tags:
  - book/silent-silicon
  - book/chapter
---

# Chapter 08 — Secret Hygiene, Keychain Isolation & Configuration Profiles

![Chapter 08 — Secret Hygiene, Keychain Isolation, and Profiles: On-Demand Lookups and Zero Ambient Shell Exports](../assets/diagram-08-secret-hygiene-keychain-profiles.png)


## Working Thesis

Zero-daemon systems lose their security and auditability advantages if
credentials, tokens, or network/device configuration profiles are
scattered in plaintext files, environment dumps, or unverified scripts.
Keeping secrets isolated in macOS Keychain, resolving them on demand
when needed, and applying versioned, inspectable configuration profiles
protects both local vaults and connected devices without background
secret agents.

## Current State & Constraints

- **Target Hardware & OS (KNOWN):** Apple M4 MacBook Air (macOS 27.0)
  and iPhone 16 Pro (iOS 27.0) using Zsh, macOS Keychain, encrypted APFS
  .sparsebundle vaults, and device/network configuration profiles
  (.mobileconfig).

- **Zero-Daemon & Hygiene Rules (KNOWN):** Resolves secrets on demand
  rather than keeping long-lived credential daemons or unencrypted
  secret caches in memory/disk; forbids committing or pasting live
  secrets, keys, or tokens into repositories, logs, or prompts.

- **Boundary Conditions (KNOWN):** Keychain storage protects secrets at
  rest under OS access controls, while configuration profiles (such as
  DNS privacy, hardening, Wi-Fi, or VPN/mesh profiles) shape device
  behavior across macOS/iOS—requiring read-only inspection before
  applying or changing profiles.

- **Measured Keychain/Profile Checks (`KNOWN`) & Interactive Install (`UNKNOWN`):** Read-only Keychain listing (`32–34 ms` on `2026-12-05`) and `keychain_mobileconfig_verify_ms` (`807.702 ms` on `2026-12-15T212052Z`) are `KNOWN`; interactive iOS `.mobileconfig` installation/unlock latency remains `UNKNOWN`.
  timings and Keychain lookup latencies under repeated on-demand
  invocations on macOS 27.0 remain to be measured in dedicated runs.


### Where Secrets Leak in Everyday Tooling

Most credential leaks in local engineering workflows do not come from
exotic exploits—they happen through ordinary convenience:

- **Plaintext config and .env files:** Secrets written into scripts,
  config files, or workspace directories where backups, shell history,
  or accidental commits can expose them.

- **Verbose command output and logs:** Passing tokens or credentials on
  command lines or printing environment/debug output where terminal
  scrollback or log files capture them.

- **Copied clipboards and scratch files:** Temporary paste buffers or
  scratch notes holding sensitive values long after the immediate task
  finishes.

A zero-daemon system treats any secret written in plaintext to a
workspace or log as a boundary violation.

### Keychain Isolation and On-Demand Resolution

Instead of storing secrets in flat files or keeping persistent
background unlock daemons running, store sensitive credentials in
**macOS Keychain** and resolve them explicitly when an authorized
command needs them:

1.  **Store in Keychain, Reference by Identifier:** Keep actual secret
    values inside Keychain items and reference them in scripts or
    configuration workflows by service/account/label identifiers rather
    than hardcoding values.

2.  **Resolve Scoped and Short-Lived:** Fetch or pass a secret only to
    the specific operation that requires it—such as unlocking an
    encrypted APFS .sparsebundle vault or provisioning a profile—rather
    than exporting secrets globally into long-lived shell environments.

3.  **Scrub Sensitive Buffers:** Clear or avoid retaining sensitive
    strings in scratch files, clipboard history, or diagnostic logs.

- **Keychain Identifier-Only Lookup Boundaries:** Restrict stored metadata, CLI arguments, and configuration manifests to non-secret lookup identifiers (service, account, or label attributes) rather than secret material or broad wildcard queries, and verify target keychain/scope and access conditions explicitly before requesting secret resolution on demand.

### Configuration Profiles as Declarative State

On Apple platforms (macOS 27.0 and iOS 27.0), network, DNS privacy,
hardening, and VPN/mesh settings can be packaged as structured
configuration profiles (.mobileconfig) rather than applied via ad-hoc
manual clicks or brittle background scripts.

Treating configuration profiles cleanly means:

- **Separating structure from secrets:** Keep profile structure
  auditable and free of raw hardcoded credentials—resolving required
  secrets via Keychain during build/signing rather than embedding
  plaintext secrets in source templates.

- **Signing and integrity checks:** Code-sign profiles where required
  and verify file integrity/digests before installing or distributing
  them.

- **Ordering changes deliberately:** When a set of profiles covers
  distinct concerns (such as DNS privacy, hardening, Wi-Fi, and
  mesh/VPN), apply and verify them in a clear, documented order so
  interactions are easy to diagnose.

### Auditability and Least Privilege

Good secret and profile hygiene aligns directly with zero-daemon
engineering principles:

- **Inspect before changing:** Check installed profiles, Keychain
  references, and target paths using read-only commands before
  installing, updating, or removing anything.

- **Keep blast radius small:** Scope permissions, entitlements, and
  profile payloads strictly to what is needed—avoiding broad or
  catch-all settings.

- **Document rollback paths:** Know how to remove or revert a profile or
  restore a prior known-good configuration if network connectivity or
  device behavior changes unexpectedly.

## V4 Deep-Dive Expansion (08)

### Keychain Item Scoping & Identifier-Only Lookups

Secrets and credentials belong in OS-managed credential stores such as the macOS Keychain rather than hardcoded in scripts, committed to repositories, or written to plaintext logs. Even when using Keychain, broad queries or careless logging can expose sensitive material or match unintended items.

Apply strict Keychain hygiene:

- **Scope Items Explicitly:** Tag each Keychain entry with clear service, account, and access attributes so lookups target a specific item rather than relying on loose wildcard matches.
- **Pass Identifiers, Never Raw Secrets in CLI/Logs:** Reference credentials by key name or identifier in scripts, configuration manifests, and diagnostic logs, and never echo secret values in command output or error messages.
- **Keep Lookups On-Demand:** Query secrets only at the moment an explicit operation requires them rather than caching plaintext secrets in environment files or long-lived shell exports.

### Configuration Profile (.mobileconfig) Lifecycle

Signed or structured configuration profiles (`.mobileconfig`) standardize device and network settings across Apple devices, but profiles that bundle credentials, VPN/DNS endpoints, or hardening policies carry real operational impact if misconfigured or left stale.

Manage profile lifecycles deliberately:

- **Inspect Payloads Before Deployment:** Review profile identifiers, payload types, target scopes, and placeholder resolution before installing or signing a profile.
- **Avoid Embedded Plaintext Secrets:** Resolve sensitive values dynamically during build/packaging from Keychain or secure inputs rather than leaving raw secrets inside source templates.
- **Track Versions & Clean Removal:** Version profile payloads clearly and keep explicit uninstall/removal steps ready when testing or retiring a configuration.

### Credential Rotation, Revocation & Leak Recovery

Keys expire, devices get replaced or retired, and credentials can occasionally be exposed in a draft file or terminal history. A clear rotation and recovery procedure prevents scrambling during an incident.

Handle rotation and exposure cleanly:

- **Rotate on Schedule & on Change:** Issue new credentials or profiles, verify the updated path end-to-end, and retire old entries cleanly rather than waiting for an outage.
- **Revoke & Replace Immediately on Suspected Exposure:** If a secret or token may have been exposed, revoke or rotate it immediately, update the Keychain/profile reference, and scrub any accidental copies from working or staged files.
- **Verify Post-Rotation Access:** Run a targeted check confirming the new credential works and stale or revoked material is no longer accepted.



## Unique V4 Engineering Notes (08)

### Scoping Keychain Queries to Exact Identifiers

Store sensitive credentials in the macOS Keychain and look them up by explicit service and account identifiers rather than broad searches. Referencing identifiers instead of raw secrets in logs and scripts reduces accidental exposure.

### Inspecting Configuration Profiles Before Use

Configuration profiles (`.mobileconfig`) should be reviewed for target scope, payload settings, and secret placeholders before installation or signing. Avoiding hardcoded secrets in profile templates keeps updates clean and auditable.

### Rotating Credentials and Retiring Stale Entries

Replace credentials and profiles on a predictable schedule or whenever access changes, then verify that new lookups succeed and old entries are retired. Prompt rotation and cleanup limit exposure if a key or token is ever questioned.

### Verifying Clean Removal After Testing

When testing configuration profiles or temporary credentials, remove test items explicitly and confirm no stray secret material remains in scripts, environment files, or staging directories.

### Scoping Keychain Queries to Exact Identifiers — Pre-Run State & Boundary Checks

Store sensitive credentials in the macOS Keychain and look them up by explicit service and account identifiers rather than broad searches. Referencing identifiers instead of raw secrets in logs and scripts reduces accidental exposure. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Inspecting Configuration Profiles Before Use — Pre-Run State & Boundary Checks

Configuration profiles (`.mobileconfig`) should be reviewed for target scope, payload settings, and secret placeholders before installation or signing. Avoiding hardcoded secrets in profile templates keeps updates clean and auditable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Rotating Credentials and Retiring Stale Entries — Pre-Run State & Boundary Checks

Replace credentials and profiles on a predictable schedule or whenever access changes, then verify that new lookups succeed and old entries are retired. Prompt rotation and cleanup limit exposure if a key or token is ever questioned. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Verifying Clean Removal After Testing — Pre-Run State & Boundary Checks

When testing configuration profiles or temporary credentials, remove test items explicitly and confirm no stray secret material remains in scripts, environment files, or staging directories. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Scoping Keychain Queries to Exact Identifiers — Failure & Recovery Handling

Store sensitive credentials in the macOS Keychain and look them up by explicit service and account identifiers rather than broad searches. Referencing identifiers instead of raw secrets in logs and scripts reduces accidental exposure. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Inspecting Configuration Profiles Before Use — Failure & Recovery Handling

Configuration profiles (`.mobileconfig`) should be reviewed for target scope, payload settings, and secret placeholders before installation or signing. Avoiding hardcoded secrets in profile templates keeps updates clean and auditable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Rotating Credentials and Retiring Stale Entries — Failure & Recovery Handling

Replace credentials and profiles on a predictable schedule or whenever access changes, then verify that new lookups succeed and old entries are retired. Prompt rotation and cleanup limit exposure if a key or token is ever questioned. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Verifying Clean Removal After Testing — Failure & Recovery Handling

When testing configuration profiles or temporary credentials, remove test items explicitly and confirm no stray secret material remains in scripts, environment files, or staging directories. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Scoping Keychain Queries to Exact Identifiers — Post-Run Verification & Cleanup

Store sensitive credentials in the macOS Keychain and look them up by explicit service and account identifiers rather than broad searches. Referencing identifiers instead of raw secrets in logs and scripts reduces accidental exposure. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Inspecting Configuration Profiles Before Use — Post-Run Verification & Cleanup

Configuration profiles (`.mobileconfig`) should be reviewed for target scope, payload settings, and secret placeholders before installation or signing. Avoiding hardcoded secrets in profile templates keeps updates clean and auditable. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Rotating Credentials and Retiring Stale Entries — Post-Run Verification & Cleanup

Replace credentials and profiles on a predictable schedule or whenever access changes, then verify that new lookups succeed and old entries are retired. Prompt rotation and cleanup limit exposure if a key or token is ever questioned. Explicit command boundaries and read-only checks keep state changes auditable across each run.

### Verifying Clean Removal After Testing — Post-Run Verification & Cleanup

When testing configuration profiles or temporary credentials, remove test items explicitly and confirm no stray secret material remains in scripts, environment files, or staging directories. Explicit command boundaries and read-only checks keep state changes auditable across each run.

## Verification & Failure Recovery

- **Read-Only Profile & Keychain Check:** Before and after profile or
  vault operations, inspect installed profiles and workspace files
  read-only (such as profile listing commands, ls, and digest checks)
  and confirm no secret values appear in plain text files, scripts, or
  logs.

- **Failure Mode — Rejected Profile, Missing Keychain Entry, or
  Connectivity Drop:** If a profile fails validation/installation, a
  Keychain lookup is missing/denied, or a network/VPN profile disrupts
  connectivity, halt further profile changes and inspect status/logs
  read-only first.

- **Rollback / Recovery Path:** Remove or roll back the newly applied
  profile to restore the prior verified network/configuration baseline,
  verify Keychain item labels without exposing secret contents, and
  re-run read-only checks before retrying.

## Notes & Follow-Ups

- Link supporting notes with
  \[\[research/architecture-decisions\|Architecture Decisions
  (ADRs)]].

- Link supporting notes with
  \[\[research/benchmarks-and-traces\|Benchmarks, Traces & Hardware
  Notes]] (`KNOWN` for non-interactive `keychain_mobileconfig_verify_ms` at `807.702 ms`; interactive iOS profile install/unlock remains `UNKNOWN`).

- Cross-reference
  \[\[chapters/09-terminal-ergonomics-cleanup-harnesses\|09 — Terminal
  Ergonomics, Shell Workflows & Safe Cleanup Harnesses]] for
  day-to-day Zsh execution and cleanup patterns.
