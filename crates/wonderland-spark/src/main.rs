mod backend;
mod config;

use anyhow::{bail, ensure, Context, Result};
use backend::vfkit::{spawn_gvproxy, spawn_vfkit, RuntimePaths};
use config::SparkConfig;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread;
use std::time::Duration;

fn parse_args() -> Result<(String, PathBuf, bool)> {
    let mut args = env::args().skip(1);
    let subcmd = args.next().unwrap_or_else(|| "status".to_string());
    let mut spark_dir: Option<PathBuf> = None;
    let mut interactive = false;

    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--spark-dir" => {
                let val = args.next().context("--spark-dir requires a path")?;
                spark_dir = Some(PathBuf::from(val));
            }
            "--interactive" => {
                interactive = true;
            }
            other => bail!("unknown argument: {other}"),
        }
    }

    let spark_dir = spark_dir.context("missing required --spark-dir <path>")?;
    Ok((subcmd, spark_dir, interactive))
}

fn read_pid(pid_path: &Path) -> Option<u32> {
    let raw = fs::read_to_string(pid_path).ok()?;
    raw.trim().parse::<u32>().ok()
}

fn is_pid_alive(pid: u32) -> bool {
    Command::new("kill")
        .args(["-0", &pid.to_string()])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn stop_pid_file(pid_path: &Path) {
    if let Some(pid) = read_pid(pid_path) {
        if is_pid_alive(pid) {
            let _ = Command::new("kill")
                .args(["-TERM", &pid.to_string()])
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .status();
        }
    }
    let _ = fs::remove_file(pid_path);
}

fn cleanup_sockets(paths: &RuntimePaths) {
    for sock in [
        &paths.gvproxy_sock,
        &paths.vfkit_net_sock,
        &paths.vsock_path,
    ] {
        let _ = fs::remove_file(sock);
    }
    if let Ok(entries) = fs::read_dir(&paths.run_dir) {
        for entry in entries.flatten() {
            let name = entry.file_name();
            let name_str = name.to_string_lossy();
            if name_str.starts_with("vfkit-")
                && name_str.ends_with(".sock")
                && name_str != "vfkit-net.sock"
            {
                let _ = fs::remove_file(entry.path());
            }
        }
    }
}

fn cmd_validate(spark_dir: &Path) -> Result<()> {
    let cfg_path = spark_dir.join("spark.toml");
    let cfg = SparkConfig::load(&cfg_path)?;
    println!(
        "OK: validated {} (veil={}, node={}, cpus={}x{}MiB, distro={})",
        cfg.spark.name,
        cfg.spark.veil,
        cfg.spark.node,
        cfg.compute.vcpus,
        cfg.compute.memory_mib,
        cfg.image.distro
    );
    Ok(())
}

fn cmd_up(spark_dir: &Path, interactive: bool) -> Result<()> {
    let cfg = SparkConfig::load(&spark_dir.join("spark.toml"))?;
    let paths = RuntimePaths::from_spark_dir(spark_dir);

    ensure!(
        cfg.network.gvproxy_bin.exists(),
        "gvproxy binary not found at {}",
        cfg.network.gvproxy_bin.display()
    );
    ensure!(
        cfg.network.vfkit_bin.exists(),
        "vfkit binary not found at {}",
        cfg.network.vfkit_bin.display()
    );

    let _gv = spawn_gvproxy(&cfg, &paths)?;
    let (mut vm, _tty_guard) = spawn_vfkit(&cfg, &paths, interactive)?;
    println!(
        "STARTED: spark={} run_dir={} interactive={}",
        cfg.spark.name,
        paths.run_dir.display(),
        interactive
    );
    if interactive {
        let _ = vm.wait()?;
    }
    Ok(())
}

fn cmd_down(spark_dir: &Path) -> Result<()> {
    let paths = RuntimePaths::from_spark_dir(spark_dir);
    stop_pid_file(&paths.vfkit_pid);
    stop_pid_file(&paths.gvproxy_pid);
    cleanup_sockets(&paths);
    println!("STOPPED: cleaned sockets and PIDs in {}", paths.run_dir.display());
    Ok(())
}

fn cmd_status(spark_dir: &Path) -> Result<()> {
    let paths = RuntimePaths::from_spark_dir(spark_dir);
    let gv_state = match read_pid(&paths.gvproxy_pid) {
        Some(pid) if is_pid_alive(pid) => format!("running(pid={pid})"),
        Some(pid) => format!("stale(pid={pid})"),
        None => "stopped".to_string(),
    };
    let vm_state = match read_pid(&paths.vfkit_pid) {
        Some(pid) if is_pid_alive(pid) => format!("running(pid={pid})"),
        Some(pid) => format!("stale(pid={pid})"),
        None => "stopped".to_string(),
    };
    println!("spark_dir={}\ngvproxy={}\nvfkit={}", spark_dir.display(), gv_state, vm_state);
    Ok(())
}

fn has_vsock_socket(paths: &RuntimePaths) -> bool {
    if paths.vsock_path.exists() {
        return true;
    }
    let Ok(entries) = fs::read_dir(&paths.run_dir) else {
        return false;
    };
    entries.flatten().any(|entry| {
        let name = entry.file_name();
        let name_str = name.to_string_lossy();
        name_str.starts_with("vfkit-")
            && name_str.ends_with(".sock")
            && name_str != "vfkit-net.sock"
    })
}

fn cmd_health(spark_dir: &Path) -> Result<()> {
    let cfg = SparkConfig::load(&spark_dir.join("spark.toml"))?;
    let paths = RuntimePaths::from_spark_dir(spark_dir);

    let gv_alive = read_pid(&paths.gvproxy_pid).map(is_pid_alive).unwrap_or(false);
    let vm_alive = read_pid(&paths.vfkit_pid).map(is_pid_alive).unwrap_or(false);
    let mut gv_sock_ok = paths.gvproxy_sock.exists();
    let mut net_sock_ok = paths.vfkit_net_sock.exists();
    let mut vsock_ok = !cfg.vsock.enabled || has_vsock_socket(&paths);

    for _ in 0..50 {
        gv_sock_ok = paths.gvproxy_sock.exists();
        net_sock_ok = paths.vfkit_net_sock.exists();
        vsock_ok = !cfg.vsock.enabled || has_vsock_socket(&paths);
        if gv_sock_ok && net_sock_ok && vsock_ok {
            break;
        }
        thread::sleep(Duration::from_millis(100));
    }

    println!(
        "health: spark={} engine={} cli={} gvproxy_alive={} vfkit_alive={} gvproxy_sock={} net_sock={} vsock_sock={}",
        cfg.spark.name,
        cfg.container_runtime.engine,
        cfg.container_runtime.cli,
        gv_alive,
        vm_alive,
        gv_sock_ok,
        net_sock_ok,
        vsock_ok
    );

    if !gv_alive || !vm_alive || !gv_sock_ok || !net_sock_ok || !vsock_ok {
        bail!(
            "spark '{}' unhealthy (gvproxy_alive={}, vfkit_alive={}, gvproxy_sock={}, net_sock={}, vsock_sock={})",
            cfg.spark.name,
            gv_alive,
            vm_alive,
            gv_sock_ok,
            net_sock_ok,
            vsock_ok
        );
    }

    println!(
        "guest_probe: run `{} --version && {} info` inside {} ({}) over vsock port {}",
        cfg.container_runtime.cli,
        cfg.container_runtime.cli,
        cfg.spark.name,
        cfg.image.distro,
        cfg.vsock.agent_port
    );
    Ok(())
}

fn main() -> Result<()> {
    let (subcmd, spark_dir, interactive) = parse_args()?;
    match subcmd.as_str() {
        "validate" => cmd_validate(&spark_dir),
        "up" => cmd_up(&spark_dir, interactive),
        "shell" => cmd_shell(&spark_dir),
        "down" => cmd_down(&spark_dir),
        "status" => cmd_status(&spark_dir),
        "health" => cmd_health(&spark_dir),
        other => bail!("unknown subcommand '{other}'; expected validate|up|down|status|health"),
    }
}

fn read_live_pid(pid_path: &Path) -> Option<i32> {
    let raw = fs::read_to_string(pid_path).ok()?;
    let pid: i32 = raw.trim().parse().ok()?;
    if pid <= 0 {
        return None;
    }
    let alive = Command::new("kill")
        .args(["-0", &pid.to_string()])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false);
    if alive {
        Some(pid)
    } else {
        None
    }
}

fn resolve_shell_transport(cfg: &SparkConfig, paths: &RuntimePaths) -> Result<(String, Vec<String>)> {
    if let Some(fwd) = cfg
        .network
        .port_forwards
        .iter()
        .find(|pf| pf.guest_port == 22 || pf.host_port == 22222)
    {
        return Ok((
            "ssh".to_string(),
            vec![
                "-o".to_string(),
                "BatchMode=yes".to_string(),
                "-o".to_string(),
                "ConnectTimeout=2".to_string(),
                "-o".to_string(),
                "StrictHostKeyChecking=no".to_string(),
                "-o".to_string(),
                "UserKnownHostsFile=/dev/null".to_string(),
                "-p".to_string(),
                fwd.host_port.to_string(),
                format!("root@{}", fwd.host_ip),
                format!(
                    "export WL_SPARK_NAME=\"{name}\"; if [ -r /etc/profile.d/wonderland-prompt.sh ]; then . /etc/profile.d/wonderland-prompt.sh; fi; exec sh -l",
                    name = cfg.spark.name.replace('"', "")
                ),
            ],
        ));
    }

    bail!(
        "strict guest transport required for spark '{}': no guest SSH forward (port 22 / 22222) configured and vsock socket is {}",
        cfg.spark.name,
        paths.vsock_path.display()
    )
}

fn cmd_shell(spark_dir: &Path) -> Result<()> {
    let cfg = SparkConfig::load(&spark_dir.join("spark.toml"))?;
    let paths = RuntimePaths::from_spark_dir(spark_dir);

    let gv_pid = read_live_pid(&paths.gvproxy_pid);
    let vm_pid = read_live_pid(&paths.vfkit_pid);
    ensure!(
        gv_pid.is_some() && vm_pid.is_some(),
        "spark '{}' is not running (gvproxy_pid={:?}, vfkit_pid={:?}); start it non-blocking first",
        cfg.spark.name,
        gv_pid,
        vm_pid
    );

    let (shell_program, shell_args) = resolve_shell_transport(&cfg, &paths)?;
    let mut argv = Vec::with_capacity(1 + shell_args.len());
    argv.push(shell_program);
    argv.extend(shell_args);
    let (program, args) = argv
        .split_first()
        .ok_or_else(|| anyhow::anyhow!("empty shell command argv"))?;

    let mut child = Command::new(program)
        .args(args)
        .stdin(Stdio::inherit())
        .stdout(Stdio::inherit())
        .stderr(Stdio::inherit())
        .spawn()
        .with_context(|| format!("failed launching shell client '{}'", program))?;

    let status = child.wait().context("failed waiting on shell client")?;
    use std::io::Write as _;
    std::io::stdout().flush().ok();
    if !status.success() {
        bail!("shell session exited with status {:?}", status.code());
    }
    Ok(())
}

