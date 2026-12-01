from dataclasses import dataclass, field
from pathlib import Path

GOLDEN_DEBIAN_TAG = "wonderland/golden-debian:0.1.0"
GOLDEN_DEBIAN_SHA256 = "4fe3b56eb5df40f8f433217d3f2491193aa1d4d954c542edbea2b231e67b0e58"


@dataclass
class SparkConfig:
    workspace_root: Path = Path("/Users/wonderland/Wonderland")
    spark_id: str = "spark-trixie-01"
    cpus: int = 2
    memory_mb: int = 2048
    golden_rootfs_path: Path = field(
        default_factory=lambda: Path(
            "/Users/wonderland/Wonderland/images/debian-golden/out/golden-debian-trixie-0.1.0.img"
        )
    )
    golden_rootfs_sha256: str = GOLDEN_DEBIAN_SHA256
    kernel_path: Path = field(
        default_factory=lambda: Path("/Users/wonderland/Wonderland/assets/Image")
    )
    initrd_path: Path = field(
        default_factory=lambda: Path("/Users/wonderland/Wonderland/assets/initramfs-virt.img")
    )
    disk_path: Path | None = None
    socket_path: Path = Path("/tmp/gvproxy.sock")
    serial_log: Path = field(default_factory=lambda: Path("/tmp/vfkit_serial.log"))

    def resolved_disk_path(self) -> Path:
        if self.disk_path is not None:
            return Path(self.disk_path)
        return Path(f"/tmp/wonderland-sparks/{self.spark_id}-rootfs.img")
