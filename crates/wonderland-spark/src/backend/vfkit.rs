use std::fs::{self, OpenOptions};
use std::io;
use std::os::unix::io::AsRawFd;
use std::os::unix::net::UnixDatagram;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use anyhow::{bail, Context, Result};

use crate::config::SparkConfig;

const GVPROXY_READY_TIMEOUT: Duration = Duration::from_secs(5);
const GVPROXY_POLL_INTERVAL: Duration = Duration::from_millis(25);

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

pub struct RawTtyGuard {
    fd: i32,
    orig: libc::termios,
}

impl RawTtyGuard {
    fn enter_if_tty() -> Result<Option<Self>> {
        let stdin = io::stdin();
        let fd = stdin.as_raw_fd();
        unsafe {
            if libc::isatty(fd) != 1 {
                return Ok(None);
            }
            let mut orig: libc::termios = std::mem::zeroed();
            if libc::tcgetattr(fd, &mut orig) != 0 {
                return Err(io::Error::last_os_error()).context("failed reading terminal attributes");
            }
            let mut raw = orig;
            libc::cfmakeraw(&mut raw);
            if libc::tcsetattr(fd, libc::TCSANOW, &raw) != 0 {
                return Err(io::Error::last_os_error()).context("failed enabling raw TTY mode");
            }
            Ok(Some(Self { fd, orig }))
        }
    }
}

impl Drop for RawTtyGuard {
    fn drop(&mut self) {
        unsafe {
            let _ = libc::tcsetattr(self.fd, libc::TCSANOW, &self.orig);
        }
    }
}

fn wait_for_vfkit_net_socket(
    sock_path: &Path,
    child: &mut Child,
    timeout: Duration,
    poll_interval: Duration,
) -> Result<()> {
    let deadline = Instant::now() + timeout;

    loop {
        if let Some(status) = child
            .try_wait()
            .context("failed polling gvproxy child status")?
        {
            bail!(
                "gvproxy exited ({status}) before binding vfkit socket {}",
                sock_path.display()
            );
        }

        if sock_path.exists() {
            if let Ok(probe) = UnixDatagram::unbound() {
                if probe.connect(sock_path).is_ok() {
                    return Ok(());
                }
            }
        }

        if Instant::now() >= deadline {
            bail!(
                "timed out after {:?} waiting for gvproxy socket {}",
                timeout,
                sock_path.display()
            );
        }

        thread::sleep(poll_interval);
    }
}

pub fn spawn_gvproxy(cfg: &SparkConfig, paths: &RuntimePaths) -> Result<Child> {
    fs::create_dir_all(&paths.run_dir).context("failed creating spark runtime directory")?;
    let _ = fs::remove_file(&paths.gvproxy_sock);
    let _ = fs::remove_file(&paths.vfkit_net_sock);

    let log_file = OpenOptions::new()
        .create(true)
        .append(true)
        .open(&paths.serial_log)
        .context("failed opening console/runtime log")?;
    let err_file = log_file
        .try_clone()
        .context("failed cloning console/runtime log handle")?;

    let mut cmd = Command::new(&cfg.network.gvproxy_bin);
    cmd.arg("--ssh-port").arg("22222");
    cmd.arg("--listen-vfkit")
        .arg(format!("unixgram://{}", paths.vfkit_net_sock.display()))
        .arg("--listen")
        .arg(format!("unix://{}", paths.gvproxy_sock.display()))
        .stdin(Stdio::null())
        .stdout(Stdio::from(log_file))
        .stderr(Stdio::from(err_file));

    let mut child = cmd.spawn().context("failed spawning gvproxy")?;
    fs::write(&paths.gvproxy_pid, child.id().to_string())
        .context("failed writing gvproxy pid file")?;

    if let Err(err) = wait_for_vfkit_net_socket(
        &paths.vfkit_net_sock,
        &mut child,
        GVPROXY_READY_TIMEOUT,
        GVPROXY_POLL_INTERVAL,
    ) {
        let _ = child.kill();
        let _ = child.wait();
        return Err(err);
    }

    Ok(child)
}

pub fn spawn_vfkit(
    cfg: &SparkConfig,
    paths: &RuntimePaths,
    interactive: bool,
) -> Result<(Child, Option<RawTtyGuard>)> {
    fs::create_dir_all(&paths.run_dir).context("failed creating spark runtime directory")?;

    let log_file = OpenOptions::new()
        .create(true)
        .append(true)
        .open(&paths.serial_log)
        .context("failed opening console/runtime log")?;
    let err_file = log_file
        .try_clone()
        .context("failed cloning console/runtime log handle")?;

    let rootfs_dev = format!("virtio-blk,path={}", cfg.image.rootfs_path.display());
    let local_sock = paths.run_dir.join(format!("vfkit-{:x}.sock", std::process::id()));
    let _ = fs::remove_file(&local_sock);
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
        .arg("--kernel")
        .arg(&cfg.image.kernel_path)
        .arg("--initrd")
        .arg(&cfg.image.initrd_path)
        .arg("--kernel-cmdline")
        .arg(&cfg.image.cmdline)
        .arg("--device")
        .arg(rootfs_dev)
        .arg("--device")
        .arg(net_dev)
        .arg("--device")
        .arg(if interactive {
            "virtio-serial,stdio".to_string()
        } else {
            format!("virtio-serial,logFilePath={}", paths.serial_log.display())
        });

    for share in &cfg.mounts.shares {
        let _ = share.read_only;
        cmd.arg("--device").arg(format!(
            "virtio-fs,sharedDir={},mountTag={}",
            share.host_path.display(),
            share.tag
        ));
    }

    if cfg.vsock.enabled {
        fs::create_dir_all(&paths.run_dir)
            .with_context(|| format!("failed to create run dir {}", paths.run_dir.display()))?;
        let _ = fs::remove_file(&paths.vsock_path);
        cmd.arg("--device").arg(format!(
            "virtio-vsock,port={},socketURL={},listen",
            cfg.vsock.agent_port,
            paths.vsock_path.display()
        ));
    }

    let tty_guard = if interactive {
        let guard = RawTtyGuard::enter_if_tty()?;
        cmd.stdin(Stdio::inherit())
            .stdout(Stdio::inherit())
            .stderr(Stdio::from(err_file));
        guard
    } else {
        cmd.stdin(Stdio::null())
            .stdout(Stdio::from(log_file))
            .stderr(Stdio::from(err_file));
        None
    };

    let mut child = cmd.spawn().context("failed spawning vfkit")?;
    fs::write(&paths.vfkit_pid, child.id().to_string())
        .context("failed writing vfkit pid file")?;

    if let Err(err) = child.try_wait() {
        let _ = child.kill();
        let _ = child.wait();
        return Err(err).context("failed checking vfkit initial state");
    }

    Ok((child, tty_guard))
}
