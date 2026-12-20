mod backend;
mod config;

use anyhow::{anyhow, bail, ensure, Context, Result};
use backend::vfkit::{spawn_gvproxy, spawn_vfkit, RuntimePaths};
use config::SparkConfig;
use serde::Deserialize;
use serde_json::json;
use std::env;
use std::fs;
use std::io::{BufRead, BufReader, Read as _, Write as _};
use std::os::unix::net::UnixStream;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

const DEFAULT_PROBE_TIMEOUT_MS: u64 = 10_000;
const VSOCK_POLL_INTERVAL_MS: u64 = 25;
const MAX_VSOCK_FRAME_BYTES: usize = 1024 * 1024; // 1 MiB fail-closed cap

struct CliArgs {
    subcmd: String,
    spark_dir: PathBuf,
    interactive: bool,
    cmd: Option<String>,
    timeout_ms: u64,
}

#[derive(Debug, Deserialize)]
struct VsockAgentResponse {
    ok: bool,
    exit_code: Option<i32>,
    timed_out: bool,
    stdout: String,
    stderr: String,
    #[serde(default)]
    error: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum ProvenanceClass {
    VsockAttested,
    NonProvenanceFallback,
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct SessionContext {
    transport: &'static str,
    provenance: ProvenanceClass,
    can_write_crystal: bool,
}

impl SessionContext {
    fn vsock_probe() -> Self {
        Self {
            transport: "vsock",
            provenance: ProvenanceClass::VsockAttested,
            can_write_crystal: false, // Crystal writes always require Veil promotion gates
        }
    }

    fn ssh_fallback() -> Self {
        Self {
            transport: "ssh_fallback",
            provenance: ProvenanceClass::NonProvenanceFallback,
            can_write_crystal: false,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
struct ProbeReport {
    transport_up: bool,
    agent_attested: bool,
    rtt_status: &'static str,
}

impl ProbeReport {
    fn from_probe(transport_up: bool, response_ok: bool, rtt_ms: Option<u64>) -> Self {
        match (transport_up, response_ok, rtt_ms) {
            (true, true, Some(_)) => Self {
                transport_up: true,
                agent_attested: true,
                rtt_status: "KNOWN",
            },
            _ => Self {
                transport_up,
                agent_attested: false,
                rtt_status: "UNKNOWN",
            },
        }
    }
}

fn validate_frame_bytes(len: usize, max_bytes: usize) -> Result<()> {
    ensure!(
        len <= max_bytes,
        "FRAME_TOO_LARGE: vsock response {} bytes exceeds cap {} bytes",
        len,
        max_bytes
    );
    Ok(())
}

fn read_bounded_line<R: BufRead>(reader: &mut R, max_bytes: usize) -> Result<String> {
    let mut limited = reader.take((max_bytes + 1) as u64);
    let mut buf = String::new();
    let n = limited
        .read_line(&mut buf)
        .context("failed reading bounded response from vsock socket")?;
    if n == 0 {
        return Ok(String::new());
    }
    validate_frame_bytes(buf.len(), max_bytes)?;
    Ok(buf)
}

fn parse_args() -> Result<CliArgs> {
    let mut args = env::args().skip(1);
    let subcmd = args.next().unwrap_or_else(|| "status".to_string());
    let mut spark_dir: Option<PathBuf> = None;
    let mut interactive = false;
    let mut cmd: Option<String> = None;
    let mut timeout_ms: u64 = DEFAULT_PROBE_TIMEOUT_MS;

    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--spark-dir" => {
                let val = args.next().context("--spark-dir requires a path")?;
                spark_dir = Some(PathBuf::from(val));
            }
            "--interactive" => {
                interactive = true;
            }
            "--cmd" => {
                let val = args.next().context("--cmd requires a command string")?;
                cmd = Some(val);
            }
            "--timeout-ms" => {
                let val = args.next().context("--timeout-ms requires milliseconds")?;
                timeout_ms = val
                    .parse::<u64>()
                    .with_context(|| format!("invalid --timeout-ms value: {val}"))?;
            }
            other => bail!("unknown argument: {other}"),
        }
    }

    let spark_dir = spark_dir.context("missing required --spark-dir <path>")?;
    Ok(CliArgs {
        subcmd,
        spark_dir,
        interactive,
        cmd,
        timeout_ms,
    })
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
            thread::sleep(Duration::from_millis(150));
            if is_pid_alive(pid) {
                let _ = Command::new("kill")
                    .args(["-KILL", &pid.to_string()])
                    .stdout(Stdio::null())
                    .stderr(Stdio::null())
                    .status();
            }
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
    println!(
        "spark_dir={}\ngvproxy={}\nvfkit={}",
        spark_dir.display(),
        gv_state,
        vm_state
    );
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

fn wait_for_vsock_socket(
    spark_name: &str,
    paths: &RuntimePaths,
    timeout_ms: u64,
) -> Result<UnixStream> {
    let deadline = Instant::now() + Duration::from_millis(timeout_ms.max(1));
    let poll = Duration::from_millis(VSOCK_POLL_INTERVAL_MS);
    let mut last_connect_err: Option<std::io::Error> = None;

    loop {
        let gv_pid = read_live_pid(&paths.gvproxy_pid);
        let vm_pid = read_live_pid(&paths.vfkit_pid);
        ensure!(
            gv_pid.is_some() && vm_pid.is_some(),
            "spark '{}' stopped while waiting for vsock socket {} (gvproxy_pid={:?}, vfkit_pid={:?})",
            spark_name,
            paths.vsock_path.display(),
            gv_pid,
            vm_pid
        );

        if paths.vsock_path.exists() {
            match UnixStream::connect(&paths.vsock_path) {
                Ok(stream) => return Ok(stream),
                Err(err)
                    if matches!(
                        err.kind(),
                        std::io::ErrorKind::NotFound
                            | std::io::ErrorKind::ConnectionRefused
                            | std::io::ErrorKind::WouldBlock
                            | std::io::ErrorKind::Interrupted
                    ) =>
                {
                    last_connect_err = Some(err);
                }
                Err(err) => {
                    return Err(err).with_context(|| {
                        format!(
                            "failed connecting to vsock socket {}",
                            paths.vsock_path.display()
                        )
                    });
                }
            }
        }

        if Instant::now() >= deadline {
            match last_connect_err {
                Some(err) => bail!(
                    "timed out after {}ms connecting to vsock socket at {} (last_error={}, gvproxy_pid={:?}, vfkit_pid={:?})",
                    timeout_ms,
                    paths.vsock_path.display(),
                    err,
                    gv_pid,
                    vm_pid
                ),
                None => bail!(
                    "timed out after {}ms waiting for vsock socket at {} (gvproxy_pid={:?}, vfkit_pid={:?})",
                    timeout_ms,
                    paths.vsock_path.display(),
                    gv_pid,
                    vm_pid
                ),
            }
        }

        thread::sleep(poll);
    }
}

fn resolve_shell_transport(cfg: &SparkConfig, paths: &RuntimePaths) -> Result<(String, Vec<String>, SessionContext)> {
    if cfg.vsock.enabled && paths.vsock_path.exists() {
        let exe = env::current_exe()
            .unwrap_or_else(|_| PathBuf::from("wonderland-spark"))
            .display()
            .to_string();
        let spark_dir = paths
            .run_dir
            .parent()
            .unwrap_or_else(|| Path::new("."))
            .display()
            .to_string();
        let probe_cmd = format!(
            "{} --version && {} info",
            cfg.container_runtime.cli, cfg.container_runtime.cli
        );
        return Ok((
            exe,
            vec![
                "probe-vsock".to_string(),
                "--spark-dir".to_string(),
                spark_dir,
                "--cmd".to_string(),
                probe_cmd,
            ],
            SessionContext::vsock_probe(),
        ));
    }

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
                    "export WL_SPARK_NAME=\"{name}\" WL_PROVENANCE=NON_PROVENANCE; if [ -r /etc/profile.d/wonderland-prompt.sh ]; then . /etc/profile.d/wonderland-prompt.sh; fi; exec sh -l",
                    name = cfg.spark.name.replace('"', "")
                ),
            ],
            SessionContext::ssh_fallback(),
        ));
    }

    bail!(
        "strict guest transport required for spark '{}': no guest SSH forward (port 22 / 22222) configured and vsock socket is {}",
        cfg.spark.name,
        paths.vsock_path.display()
    )
}

fn cmd_probe_vsock(spark_dir: &Path, cmd_opt: Option<String>, timeout_ms: u64) -> Result<()> {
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
    ensure!(
        cfg.vsock.enabled,
        "vsock is disabled in spark '{}' configuration",
        cfg.spark.name
    );

    let mut stream = wait_for_vsock_socket(&cfg.spark.name, &paths, timeout_ms)?;

    let probe_cmd = cmd_opt.unwrap_or_else(|| {
        format!(
            "{} --version && {} info",
            cfg.container_runtime.cli, cfg.container_runtime.cli
        )
    });

    stream
        .set_read_timeout(Some(Duration::from_millis(timeout_ms.max(100) + 1000)))
        .context("failed setting vsock socket read timeout")?;
    stream
        .set_write_timeout(Some(Duration::from_millis(2000)))
        .context("failed setting vsock socket write timeout")?;

    let req_line = format!(
        "{}\n",
        json!({
            "cmd": probe_cmd,
            "timeout_ms": timeout_ms,
        })
    );

    let start = Instant::now();
    stream
        .write_all(req_line.as_bytes())
        .context("failed writing request to vsock socket")?;
    stream.flush().context("failed flushing vsock socket")?;

    let mut reader = BufReader::new(&stream);
    let resp_line = read_bounded_line(&mut reader, MAX_VSOCK_FRAME_BYTES)?;
    let elapsed_ms = start.elapsed().as_secs_f64() * 1000.0;

    ensure!(
        !resp_line.is_empty(),
        "EOF with empty response from vsock socket {}",
        paths.vsock_path.display()
    );

    let resp: VsockAgentResponse = serde_json::from_str(resp_line.trim()).with_context(|| {
        format!(
            "failed parsing JSON response from vsock agent: {}",
            resp_line.trim()
        )
    })?;

    let report = ProbeReport::from_probe(true, resp.ok && !resp.timed_out, Some(elapsed_ms as u64));

    println!(
        "vsock_probe: spark={} port={} elapsed_ms={:.3} rtt_status={} agent_attested={} ok={} timed_out={} exit_code={:?} error={:?}",
        cfg.spark.name,
        cfg.vsock.agent_port,
        elapsed_ms,
        report.rtt_status,
        report.agent_attested,
        resp.ok,
        resp.timed_out,
        resp.exit_code,
        resp.error
    );

    ensure!(
        resp.ok && !resp.timed_out,
        "vsock command failed (exit_code={:?}, timed_out={}, error={:?}, stderr={})",
        resp.exit_code,
        resp.timed_out,
        resp.error,
        resp.stderr.trim()
    );

    if !resp.stdout.trim().is_empty() {
        print!("{}", resp.stdout);
    }
    Ok(())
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

    let (shell_program, shell_args, ctx) = resolve_shell_transport(&cfg, &paths)?;
    if ctx.provenance == ProvenanceClass::NonProvenanceFallback {
        eprintln!(
            "WARNING: spark={} session provenance=NON_PROVENANCE transport={} crystal_write=false",
            cfg.spark.name, ctx.transport
        );
    }

    let mut argv = Vec::with_capacity(1 + shell_args.len());
    argv.push(shell_program);
    argv.extend(shell_args);
    let (program, args) = argv
        .split_first()
        .ok_or_else(|| anyhow!("empty shell command argv"))?;

    let mut child = Command::new(program)
        .args(args)
        .stdin(Stdio::inherit())
        .stdout(Stdio::inherit())
        .stderr(Stdio::inherit())
        .spawn()
        .with_context(|| format!("failed launching shell client '{}'", program))?;

    let status = child.wait().context("failed waiting on shell client")?;
    std::io::stdout().flush().ok();
    if !status.success() {
        bail!("shell session exited with status {:?}", status.code());
    }
    Ok(())
}

fn main() -> Result<()> {
    let cli = parse_args()?;
    match cli.subcmd.as_str() {
        "validate" => cmd_validate(&cli.spark_dir),
        "up" => cmd_up(&cli.spark_dir, cli.interactive),
        "shell" => cmd_shell(&cli.spark_dir),
        "probe-vsock" => cmd_probe_vsock(&cli.spark_dir, cli.cmd, cli.timeout_ms),
        "down" => cmd_down(&cli.spark_dir),
        "status" => cmd_status(&cli.spark_dir),
        "health" => cmd_health(&cli.spark_dir),
        other => {
            bail!(
                "unknown subcommand '{other}'; expected validate|up|shell|probe-vsock|down|status|health"
            )
        }
    }
}

#[cfg(test)]
mod trust_boundary_tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn probe_timeout_preserves_unknown_rtt() {
        let report = ProbeReport::from_probe(true, false, None);
        assert!(!report.agent_attested);
        assert_eq!(report.rtt_status, "UNKNOWN");
    }

    #[test]
    fn bounded_reader_rejects_oversized_frame() {
        let oversized = format!("{}\n", "x".repeat(MAX_VSOCK_FRAME_BYTES + 1));
        let mut reader = BufReader::new(Cursor::new(oversized.into_bytes()));
        let err = read_bounded_line(&mut reader, MAX_VSOCK_FRAME_BYTES)
            .expect_err("oversized frame must fail closed");
        assert!(err.to_string().contains("FRAME_TOO_LARGE"));
    }

    #[test]
    fn bounded_reader_accepts_valid_json_frame() {
        let line = "{\"ok\":true,\"exit_code\":0,\"timed_out\":false,\"stdout\":\"ok\\n\",\"stderr\":\"\"}\n";
        let mut reader = BufReader::new(Cursor::new(line.as_bytes()));
        let got = read_bounded_line(&mut reader, MAX_VSOCK_FRAME_BYTES).expect("valid frame");
        let parsed: VsockAgentResponse = serde_json::from_str(got.trim()).expect("valid JSON");
        assert!(parsed.ok);
        assert_eq!(parsed.exit_code, Some(0));
    }

    #[test]
    fn ssh_fallback_is_non_provenance_and_read_only_for_crystal() {
        let ctx = SessionContext::ssh_fallback();
        assert_eq!(ctx.provenance, ProvenanceClass::NonProvenanceFallback);
        assert!(!ctx.can_write_crystal);
    }
}
