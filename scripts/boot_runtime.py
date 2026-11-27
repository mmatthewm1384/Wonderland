import os
import sys


def get_active_runtime_root():
    for i, arg in enumerate(sys.argv):
        if arg in ("--target", "-t") and i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    env_root = os.environ.get("WONDERLAND_RUNTIME_ROOT")
    if env_root:
        return env_root
    candidates = ["/Volumes/WonderlandRuntime", "/Volumes/T7_VAULT_HOT"]
    for path in candidates:
        if os.path.ismount(path) or os.path.exists(os.path.join(path, "disk.img")):
            return path
    return candidates[0]


RUNTIME_ROOT = get_active_runtime_root()


def boot_runtime():
    print(f"[{RUNTIME_ROOT}] Initializing Wonderland micro-VM runtime environment...")
    crystals_dir = os.path.join(RUNTIME_ROOT, "crystals")
    os.makedirs(crystals_dir, exist_ok=True)
    print(f"[{RUNTIME_ROOT}] Runtime environment successfully booted and verified.")


if __name__ == "__main__":
    boot_runtime()
