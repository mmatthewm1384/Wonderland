// crates/wonderland-spark/src/backend/vfkit.rs
use crate::config::SparkConfig;
use anyhow::{Context, Result};
use std::fs::{self, OpenOptions};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};

pub struct RuntimePaths {
    pub run_dir: PathBuf,
    pub gvproxy_sock: PathBuf,
    pub vfkit_net_sock: PathBuf,
    pub vsock_path: PathBuf,
    pub gvproxy_pid: PathBuf,
    pub vfkit_pid: PathBuf,
    pub serial_log: PathBuf,
}

impl RuntimePaths {
    pub fn from_spark_dir(spark_dir: &Path) -> Self {
        let run_dir = spark_dir.join("run");
        Self {
            gvproxy_sock: run_dir.join("gvproxy.sock"),
            vfkit_net_sock: run_dir.join("vfkit-net.sock"),
            vsock_path: run_dir.join("vsock-agent.sock"),
            gvproxy_pid: run_dir.join("gvproxy.pid"),
            vfkit_pid: run_dir.join("vfkit.pid"),
            serial_log: run_dir.join("console.log"),
            run_dir,
        }
    }
}

pub fn spawn_gvproxy(cfg: &SparkConfig, paths: &RuntimePaths) -> Result<Child> {
    fs::create_dir_all(&paths.run_dir)?;
    let _ = fs::remove_file(&paths.gvproxy_sock);
    let _ = fs::remove_file(&paths.vfkit_net_sock);

    let log_file = OpenOptions::new()
        .create(true)
        .append(true)
        .open(&paths.serial_log)
        .context("failed opening console/runtime log")?;
    let err_file = log_file.try_clone()?;

    let mut cmd = Command::new(&cfg.network.gvproxy_bin);
    cmd.arg("--listen-vfkit")
        .arg(format!("unixgram://{}", paths.vfkit_net_sock.display()))
        .arg("--listen")
        .arg(format!("unix://{}", paths.gvproxy_sock.display()))
        .stdin(Stdio::null())
        .stdout(Stdio::from(log_file))
        .stderr(Stdio::from(err_file));

    let child = cmd.spawn().context("failed spawning gvproxy")?;
    fs::write(&paths.gvproxy_pid, child.id().to_string())?;
    Ok(child)
}

pub fn spawn_vfkit(cfg: &SparkConfig, paths: &RuntimePaths) -> Result<Child> {
    let _ = fs::remove_file(&paths.vsock_path);

    let log_file = OpenOptions::new()
        .create(true)
        .append(true)
        .open(&paths.serial_log)?;
    let err_file = log_file.try_clone()?;

    let bootloader = format!(
        "linux,kernel={},initrd={},cmdline=\"{}\"",
        cfg.image.kernel_path.display(),
        cfg.image.initrd_path.display(),
        cfg.image.cmdline
    );
    let rootfs_dev = format!("virtio-blk,path={}", cfg.image.rootfs_path.display());
    let net_dev = format!(
        "virtio-net,unixSocketPath={},mac={}",
        paths.vfkit_net_sock.display(),
        cfg.network.mac_address
    );

    let mut cmd = Command::new(&cfg.network.vfkit_bin);
    cmd.arg("--cpus")
        .arg(cfg.compute.vcpus.to_string())
        .arg("--memory")
        .arg(cfg.compute.memory_mib.to_string())
        .arg("--bootloader")
        .arg(bootloader)
        .arg("--device")
        .arg(rootfs_dev)
        .arg("--device")
        .arg(net_dev)
        .arg("--device")
        .arg(format!("virtio-serial,logFilePath={}", paths.serial_log.display()));

    for share in &cfg.mounts.shares {
        let _ = share.read_only;
        cmd.arg("--device").arg(format!(
            "virtio-fs,sharedDir={},mountTag={}",
            share.host_path.display(),
            share.tag
        ));
    }

    if cfg.vsock.enabled {
        cmd.arg("--device").arg(format!(
            "virtio-vsock,port={},socketURL={},listen",
            cfg.vsock.agent_port,
            paths.vsock_path.display()
        ));
    }

    cmd.stdin(Stdio::null())
        .stdout(Stdio::from(log_file))
        .stderr(Stdio::from(err_file));

    let child = cmd.spawn().context("failed spawning vfkit")?;
    fs::write(&paths.vfkit_pid, child.id().to_string())?;
    Ok(child)
}
