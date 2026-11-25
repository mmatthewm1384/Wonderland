"""
mesh/router.py - Crystal Mesh User-Mode Networking & gvproxy Orchestration
Located at: wonderland/mesh/router.py
"""
import subprocess
import logging
import argparse
from pathlib import Path
from dataclasses import dataclass
from typing import Optional
import time

logging.basicConfig(level=logging.INFO, format="[MeshRouter] %(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger(__name__)


@dataclass
class MeshConfig:
    socket_path: Path = Path("/tmp/gvproxy.sock")
    subnet: str = "192.168.127.0/24"
    gateway: str = "192.168.127.1"
    mtu: int = 1500
    ssh_port: int = 2223
    tailscale_auth_key: Optional[str] = None


class MeshRouter:
    def __init__(self, config: MeshConfig):
        self.config = config

    def verify_prerequisites(self) -> None:
        """Ensure gvproxy binary is available on host path."""
        if not subprocess.run(["which", "gvproxy"], capture_output=True).stdout:
            raise RuntimeError("Required host binary missing: gvproxy (install via brew install gvisor-tap-vsock)")
        logger.info("Mesh networking prerequisites verified.")

    def start_gvproxy(self) -> subprocess.Popen:
        """Start gvproxy user-mode network stack daemon socket on demand."""
        self.verify_prerequisites()

        if self.config.socket_path.exists():
            self.config.socket_path.unlink()

        cmd = [
            "gvproxy",
            "-listen-vfkit", f"unixgram://{self.config.socket_path}",
            "-subnet", self.config.subnet,
            "-gatewayIP", self.config.gateway,
            "-mtu", str(self.config.mtu),
            "-ssh-port", str(self.config.ssh_port)
        ]

        logger.info(f"Launching gvproxy socket listener at {self.config.socket_path} on SSH port {self.config.ssh_port}...")
        process = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

        for _ in range(10):
            if process.poll() is not None:
                _, stderr = process.communicate()
                raise RuntimeError(f"gvproxy exited unexpectedly: {stderr.decode('utf-8', errors='ignore')}")
            if self.config.socket_path.exists():
                logger.info("gvproxy socket active and listening.")
                return process
            time.sleep(0.2)

        process.terminate()
        raise RuntimeError("Failed to initialize gvproxy socket within timeout.")


def parse_args():
    parser = argparse.ArgumentParser(description="Wonderland Crystal Mesh Router & gvproxy Bridge")
    parser.add_argument("--action", default="start", choices=["start", "stop"], help="Router action")
    parser.add_argument("--socket", type=Path, default=Path("/tmp/gvproxy.sock"), help="Path to gvproxy UNIX socket")
    parser.add_argument("--ssh-port", type=int, default=2223, help="Guest SSH access port")
    return parser.parse_args()


if __name__ == "__main__":
    args = parse_args()
    config = MeshConfig(socket_path=args.socket, ssh_port=args.ssh_port)
    router = MeshRouter(config)

    print(f"[MeshRouter] Initializing bridge on socket: {config.socket_path} with SSH port: {config.ssh_port}")

    if args.action == "start":
        try:
            proc = router.start_gvproxy()
            proc.wait()
        except KeyboardInterrupt:
            logger.info("Shutting down gvproxy router...")
            if 'proc' in locals() and proc.poll() is None:
                proc.terminate()
            if config.socket_path.exists():
                config.socket_path.unlink()
