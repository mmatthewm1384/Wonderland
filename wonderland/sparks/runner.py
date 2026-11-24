from __future__ import annotations

import argparse
import logging
import os
import pty
import shutil
import subprocess
from pathlib import Path

from wonderland.sparks.config import SparkConfig
from wonderland.sparks.rootfs import SparkRootFSBuilder

logging.basicConfig(level=logging.INFO, format="[SparkRunner] %(asctime)s - %(levelname)s - %(message)s")
logger = logging.getLogger(__name__)


class SparkRunner:
    def __init__(self, config: SparkConfig) -> None:
        self.config = config
        self.rootfs_builder = SparkRootFSBuilder(config)

    def build_vfkit_command(self) -> list[str]:
        if shutil.which("vfkit") is None:
            raise RuntimeError("Required host binary missing: vfkit")
        if not self.config.kernel_path.is_file() or self.config.kernel_path.stat().st_size == 0:
            raise FileNotFoundError(f"Kernel binary missing or empty (0B): {self.config.kernel_path}")
        if not self.config.initrd_path.is_file() or self.config.initrd_path.stat().st_size == 0:
            raise FileNotFoundError(f"Initrd binary missing or empty (0B): {self.config.initrd_path}")

        disk = self.config.resolved_disk_path()
        if not disk.exists():
            disk = self.rootfs_builder.build()

        cmd = [
            "vfkit",
            "--cpus", str(self.config.cpus),
            "--memory", str(self.config.memory_mb),
            "--bootloader",
            f"linux,kernel={self.config.kernel_path},initrd={self.config.initrd_path},cmdline=console=hvc0 root=/dev/vda rw",
            "--device", f"virtio-blk,path={disk}",
            "--device", "virtio-serial,stdio",
            "--device", "virtio-rng",
        ]
        if self.config.socket_path.exists():
            cmd.extend(["--device", f"virtio-net,unixgram={self.config.socket_path}"])
        return cmd

    def launch(self) -> tuple[subprocess.Popen[bytes], int]:
        cmd = self.build_vfkit_command()
        logger.info(f"Launching Spark [{self.config.spark_id}] via vfkit...")
        master_fd, slave_fd = pty.openpty()
        try:
            proc = subprocess.Popen(
                cmd,
                stdin=slave_fd,
                stdout=slave_fd,
                stderr=subprocess.PIPE,
                close_fds=True,
            )
        finally:
            os.close(slave_fd)
        return proc, master_fd

    def stop(
        self,
        proc: subprocess.Popen[bytes] | None,
        timeout: float = 5.0,
        master_fd: int | None = None,
        cleanup_disk: bool = False,
    ) -> int | None:
        """Stop a running Spark process via SIGTERM, escalating to SIGKILL after timeout."""
        exit_code: int | None = None
        if proc is not None:
            exit_code = proc.poll()
            if exit_code is None:
                logger.info(f"Sending SIGTERM to Spark [{self.config.spark_id}] (pid={proc.pid}, timeout={timeout}s)...")
                proc.terminate()
                try:
                    exit_code = proc.wait(timeout=timeout)
                except subprocess.TimeoutExpired:
                    logger.warning(
                        f"Spark [{self.config.spark_id}] (pid={proc.pid}) did not exit in {timeout}s; escalating to SIGKILL."
                    )
                    proc.kill()
                    exit_code = proc.wait(timeout=5.0)

        if master_fd is not None:
            try:
                os.close(master_fd)
            except OSError:
                pass

        if cleanup_disk:
            golden = self.config.golden_rootfs_path.resolve()
            disk = self.config.resolved_disk_path().resolve()
            if disk != golden and disk.exists():
                disk.unlink()

        return exit_code


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Wonderland Spark Micro-VM Launcher")
    parser.add_argument("--spark-id", default="spark-trixie-01")
    parser.add_argument("--cpus", type=int, default=2)
    parser.add_argument("--memory", type=int, default=2048)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    runner = SparkRunner(SparkConfig(spark_id=args.spark_id, cpus=args.cpus, memory_mb=args.memory))
    if args.dry_run:
        print("DRY_RUN_VFKIT_CMD:", " ".join(runner.build_vfkit_command()))
    else:
        proc: subprocess.Popen[bytes] | None = None
        master_fd: int | None = None
        try:
            proc, master_fd = runner.launch()
            logger.info(f"Spark [{args.spark_id}] running with PID {proc.pid}")
            proc.wait()
        except KeyboardInterrupt:
            logger.info("Stopping Spark instance...")
        finally:
            runner.stop(proc, timeout=5.0, master_fd=master_fd, cleanup_disk=False)
