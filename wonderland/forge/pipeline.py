"""
forge/pipeline.py - AURA-Branded Debian Trixie RootFS Builder
Located at: wonderland/forge/pipeline.py
"""
import logging
import subprocess
from dataclasses import dataclass, field
from pathlib import Path

logging.basicConfig(level=logging.INFO, format="[ForgePipeline] %(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger(__name__)

@dataclass
class ForgeContext:
    workspace_root: Path
    artifacts_produced: list[str] = field(default_factory=list)


class ForgePipeline:
    def __init__(self, rootfs_dir: Path | None = None):
        self.rootfs_dir = rootfs_dir

    def run_chroot(self, cmd: str) -> None:
        """Execute a shell command inside the debootstrapped chroot rootfs."""
        full_cmd = ["chroot", str(self.rootfs_dir), "bash", "-c", cmd]
        subprocess.run(full_cmd, check=True)

    def provision_guest_services(self) -> None:
        if self.rootfs_dir is None:
            raise ValueError("ForgePipeline.rootfs_dir must be set before provisioning guest services.")
        logger.info("Provisioning guest system services and SSH daemon...")

        # 1. Install openssh-server, systemd, and networking utilities
        self.run_chroot("apt-get update && apt-get install -y openssh-server systemd iproute2 iputils-ping")

        # 2. Enable SSH service via systemd
        self.run_chroot("systemctl enable ssh")

        # 3. Configure root SSH access (permit root login and clear password requirement)
        sshd_config_path = self.rootfs_dir / "etc/ssh/sshd_config"
        if sshd_config_path.exists():
            config_content = sshd_config_path.read_text()
            if "PermitRootLogin" in config_content:
                config_content = config_content.replace("#PermitRootLogin prohibit-password", "PermitRootLogin yes")
                config_content = config_content.replace("PermitRootLogin prohibit-password", "PermitRootLogin yes")
            else:
                config_content += "\nPermitRootLogin yes\n"
            sshd_config_path.write_text(config_content)

        # 4. Inject host SSH public key for passwordless root login (optional but recommended)
        ssh_dir = self.rootfs_dir / "root/.ssh"
        ssh_dir.mkdir(parents=True, exist_ok=True)
        
        host_pub_key = Path.home() / ".ssh/id_rsa.pub"
        if host_pub_key.exists():
            auth_keys = ssh_dir / "authorized_keys"
            auth_keys.write_text(host_pub_key.read_text())
            auth_keys.chmod(0o600)
            logger.info("Injected host SSH public key into guest root authorized_keys.")
        else:
            logger.warning("No host id_rsa.pub found; ensure root password is set if using password auth.")

        logger.info("Guest service provisioning complete.")
