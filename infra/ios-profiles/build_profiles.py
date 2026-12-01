#!/usr/bin/env python3
import getpass
import os
import plistlib
import subprocess
import sys
import uuid
from pathlib import Path

BASE_DIR = Path("/Users/wonderland/Wonderland/infra/ios-profiles")
SRC_DIR = BASE_DIR / "src"
DIST_DIR = BASE_DIR / "dist"
CERTS_DIR = BASE_DIR / "certs"

SIGNING_IDENTITY = "Developer ID Application: Matthew Mahaney (Z6U62PS86A)"
ORG_NAME = "Wonderland"

WIFI_SSID = "Wonderland-Core"
SURFSHARK_CERT_DER = CERTS_DIR / "surfshark_ikev2.der"
SURFSHARK_SERVER = "us-sea.prod.surfshark.com"

KEYCHAIN_ACCOUNT = os.environ.get("USER") or getpass.getuser()
KEYCHAIN_SERVICES = {
    "WIFI_PASSWORD": "wonderland.ios-profiles.wifi-password",
    "SURFSHARK_USER": "wonderland.ios-profiles.surfshark-user",
    "SURFSHARK_PASS": "wonderland.ios-profiles.surfshark-pass",
}


def uid() -> str:
    return str(uuid.uuid4()).upper()


def read_keychain_secret(service: str, account: str = KEYCHAIN_ACCOUNT) -> str:
    proc = subprocess.run(
        ["security", "find-generic-password", "-a", account, "-s", service, "-w"],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        return ""
    return proc.stdout.rstrip("\r\n")


def save_keychain_secret(service: str, value: str, account: str = KEYCHAIN_ACCOUNT) -> None:
    subprocess.run(
        ["security", "add-generic-password", "-U", "-a", account, "-s", service, "-w", value],
        check=True,
    )


def resolve_wifi_password() -> str:
    env_val = os.environ.get("WIFI_PASSWORD", "")
    if env_val:
        return env_val

    service = KEYCHAIN_SERVICES["WIFI_PASSWORD"]
    kc_val = read_keychain_secret(service)
    if kc_val:
        return kc_val

    if not sys.stdin.isatty():
        print(f"[INFO] {service} not set; omitting Password key from Wi-Fi payload.")
        return ""

    entered = getpass.getpass("Enter WIFI_PASSWORD (or press Enter to omit): ")
    if entered:
        save_choice = input("Save WIFI_PASSWORD to macOS Keychain? [y/N]: ").strip().lower()
        if save_choice in ("y", "yes"):
            save_keychain_secret(service, entered)
            print(f"[OK] Saved {service} to Keychain.")
    else:
        print("[INFO] No Wi-Fi password entered; omitting Password key from Wi-Fi payload.")
    return entered


def resolve_secret(env_name: str) -> str:
    env_val = os.environ.get(env_name, "")
    if env_val:
        return env_val

    service = KEYCHAIN_SERVICES[env_name]
    kc_val = read_keychain_secret(service)
    if kc_val:
        return kc_val

    print(
        f"[ERROR] Missing {env_name}. Set env var or store in Keychain:\n"
        f'  security add-generic-password -U -a "{KEYCHAIN_ACCOUNT}" -s "{service}" -w "<value>"',
        file=sys.stderr,
    )
    sys.exit(1)


def write_and_sign(filename: str, profile_dict: dict) -> None:
    unsigned_path = SRC_DIR / filename
    signed_path = DIST_DIR / filename

    with open(unsigned_path, "wb") as f:
        plistlib.dump(profile_dict, f, fmt=plistlib.FMT_XML, sort_keys=False)

    subprocess.run(["plutil", "-lint", str(unsigned_path)], check=True)
    subprocess.run(
        [
            "security",
            "cms",
            "-S",
            "-N",
            SIGNING_IDENTITY,
            "-i",
            str(unsigned_path),
            "-o",
            str(signed_path),
        ],
        check=True,
    )
    print(f"[OK] Built and signed: {signed_path}")


def build_01_dns_privacy() -> None:
    dns_payload = {
        "PayloadType": "com.apple.dnsSettings.managed",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.dns.quad9",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "Quad9 DNS-over-HTTPS",
        "PayloadDescription": "Enforces encrypted DNS over HTTPS via Quad9.",
        "DNSSettings": {
            "DNSProtocol": "HTTPS",
            "ServerURL": "https://dns.quad9.net/dns-query",
            "ServerAddresses": ["9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9"],
        },
        "OnDemandRules": [
            {
                "Action": "EvaluateConnection",
                "ActionParameters": [
                    {"DomainAction": "NeverConnect", "Domains": ["wonderland.internal", "local"]}
                ],
            },
            {"Action": "Connect"},
        ],
    }
    profile = {
        "PayloadType": "Configuration",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.profile.01-dns",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "01 - Wonderland DNS Privacy (Quad9 DoH)",
        "PayloadDescription": "System-wide encrypted DNS-over-HTTPS.",
        "PayloadOrganization": ORG_NAME,
        "PayloadRemovalDisallowed": False,
        "PayloadContent": [dns_payload],
    }
    write_and_sign("01-wonderland-dns-privacy.mobileconfig", profile)


def build_02_hardening() -> None:
    app_access_payload = {
        "PayloadType": "com.apple.applicationaccess",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.hardening.restrictions",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "iPhone 16 Pro Security Baseline",
        "allowLockScreenControlCenter": False,
        "allowLockScreenTodayView": False,
        "allowLockScreenNotificationsView": True,
        "allowAssistantWhileLocked": False,
        "allowPassbookWhileLocked": False,
        "allowDiagnosticSubmission": False,
        "forceLimitAdTracking": True,
        "allowEnterpriseAppTrust": False,
        "allowUntrustedTLSPrompt": False,
        "safariAllowAutoFill": True,
        "safariForceFraudWarning": True,
        "safariAcceptCookies": 1.5,
        "allowUSBRestrictedMode": True,
        "allowEraseContentAndSettings": False,
    }
    passcode_payload = {
        "PayloadType": "com.apple.mobiledevice.passwordpolicy",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.hardening.passcode",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "Passcode & Auto-Lock Policy",
        "allowSimple": False,
        "forcePIN": True,
        "minLength": 8,
        "requireAlphanumeric": False,
        "maxInactivity": 2,
        "maxGracePeriod": 0,
        "maxFailedAttempts": 10,
    }
    profile = {
        "PayloadType": "Configuration",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.profile.02-hardening",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "02 - Wonderland iPhone 16 Pro Hardening",
        "PayloadDescription": "Lockscreen surface reduction, passcode policy, and telemetry blocks.",
        "PayloadOrganization": ORG_NAME,
        "PayloadRemovalDisallowed": False,
        "PayloadContent": [app_access_payload, passcode_payload],
    }
    write_and_sign("02-wonderland-hardening.mobileconfig", profile)


def build_03_wifi(wifi_password: str) -> None:
    wifi_payload = {
        "PayloadType": "com.apple.wifi.managed",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.wifi.primary",
        "PayloadUUID": uid(),
        "PayloadDisplayName": f"Wi-Fi ({WIFI_SSID})",
        "SSID_STR": WIFI_SSID,
        "HIDDEN_NETWORK": False,
        "AutoJoin": True,
        "EncryptionType": "WPA3",
        "DisableAssociationMACRandomization": False,
        "ProxyType": "None",
    }
    if wifi_password:
        wifi_payload["Password"] = wifi_password

    profile = {
        "PayloadType": "Configuration",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.profile.03-wifi",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "03 - Wonderland Managed Wi-Fi",
        "PayloadDescription": "Managed WPA3 Wi-Fi profile with MAC randomization preserved.",
        "PayloadOrganization": ORG_NAME,
        "PayloadRemovalDisallowed": False,
        "PayloadContent": [wifi_payload],
    }
    write_and_sign("03-wonderland-network-wifi.mobileconfig", profile)


def build_04_mesh_vpn(surfshark_user: str, surfshark_pass: str) -> None:
    if not SURFSHARK_CERT_DER.exists():
        print(f"[SKIP] 04-wonderland-mesh-vpn.mobileconfig (missing {SURFSHARK_CERT_DER})")
        return

    root_cert_payload = {
        "PayloadType": "com.apple.security.root",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.cert.surfshark-ikev2-ca",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "Surfshark IKEv2 Root CA",
        "PayloadCertificateFileName": "surfshark_ikev2.der",
        "PayloadContent": SURFSHARK_CERT_DER.read_bytes(),
    }

    vpn_payload = {
        "PayloadType": "com.apple.vpn.managed",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.vpn.surfshark-ikev2",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "Surfshark IKEv2",
        "UserDefinedName": "Wonderland - Surfshark (IKEv2)",
        "VPNType": "IKEv2",
        "IKEv2": {
            "RemoteAddress": SURFSHARK_SERVER,
            "RemoteIdentifier": SURFSHARK_SERVER,
            "LocalIdentifier": "",
            "AuthenticationMethod": "None",
            "ExtendedAuthEnabled": 1,
            "AuthName": surfshark_user,
            "AuthPassword": surfshark_pass,
            "EnablePFS": 1,
            "EnableCertificateRevocationCheck": 0,
        },
        "OnDemandEnabled": 1,
        "OnDemandRules": [
            {"Action": "Disconnect", "InterfaceTypeMatch": "WiFi", "SSIDMatch": [WIFI_SSID]},
            {"Action": "Connect", "InterfaceTypeMatch": "WiFi"},
            {"Action": "Connect", "InterfaceTypeMatch": "Cellular"},
        ],
    }

    profile = {
        "PayloadType": "Configuration",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.wonderland.ios.profile.04-vpn",
        "PayloadUUID": uid(),
        "PayloadDisplayName": "04 - Wonderland Surfshark IKEv2 VPN",
        "PayloadDescription": "Surfshark IKEv2 tunnel with Root CA verification and On-Demand rules.",
        "PayloadOrganization": ORG_NAME,
        "PayloadRemovalDisallowed": False,
        "PayloadContent": [root_cert_payload, vpn_payload],
    }
    write_and_sign("04-wonderland-mesh-vpn.mobileconfig", profile)


if __name__ == "__main__":
    SRC_DIR.mkdir(parents=True, exist_ok=True)
    DIST_DIR.mkdir(parents=True, exist_ok=True)

    wifi_password = resolve_wifi_password()
    surfshark_user = resolve_secret("SURFSHARK_USER")
    surfshark_pass = resolve_secret("SURFSHARK_PASS")

    build_01_dns_privacy()
    build_02_hardening()
    build_03_wifi(wifi_password)
    build_04_mesh_vpn(surfshark_user, surfshark_pass)
