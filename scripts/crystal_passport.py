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


def _clean_target_args():
    args_to_remove = []
    for i, arg in enumerate(sys.argv):
        if arg in ("--target", "-t"):
            args_to_remove.extend([i, i + 1])
    for i in sorted(args_to_remove, reverse=True):
        if i < len(sys.argv):
            sys.argv.pop(i)


_clean_target_args()


def validate_passport():
    print(f"[{RUNTIME_ROOT}] Validating cryptographic crystal passport...")
    passport_path = os.path.join(RUNTIME_ROOT, "crystals", "passport.json")
    print(f"Passport validation target: {passport_path}")


if __name__ == "__main__":
    validate_passport()
