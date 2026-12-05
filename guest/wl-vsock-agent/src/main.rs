use anyhow::{anyhow, Context, Result};
use nix::sys::socket::{
    accept, bind, listen, setsockopt, socket, sockopt::ReuseAddr, AddressFamily, Backlog,
    SockFlag, SockType, VsockAddr,
};
use nix::unistd::close;
use serde::{Deserialize, Serialize};
use std::io::{BufRead, BufReader, Read, Write};
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::process::{Child, Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

const VSOCK_CID_ANY: u32 = u32::MAX;
const DEFAULT_PORT: u32 = 1024;
const DEFAULT_TIMEOUT_MS: u64 = 10_000;
const MAX_LINE_BYTES: usize = 64 * 1024;

#[derive(Deserialize)]
#[serde(untagged)]
enum Request {
    Structured {
        cmd: String,
        #[serde(default = "default_timeout_ms")]
        timeout_ms: u64,
    },
    Plain(String),
}

fn default_timeout_ms() -> u64 {
    DEFAULT_TIMEOUT_MS
}

#[derive(Serialize)]
struct Response {
    ok: bool,
    exit_code: Option<i32>,
    timed_out: bool,
    stdout: String,
    stderr: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    error: Option<String>,
}

fn read_stream_to_end<R: Read + Send + 'static>(reader: R) -> thread::JoinHandle<String> {
    thread::spawn(move || {
        let mut buf = Vec::new();
        let mut r = BufReader::new(reader);
        let _ = r.read_to_end(&mut buf);
        String::from_utf8_lossy(&buf).into_owned()
    })
}

fn run_with_timeout(cmd: &str, timeout: Duration) -> Response {
    let spawned: std::io::Result<Child> = Command::new("/bin/sh")
        .arg("-c")
        .arg(cmd)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn();

    let mut child = match spawned {
        Ok(c) => c,
        Err(e) => {
            return Response {
                ok: false,
                exit_code: None,
                timed_out: false,
                stdout: String::new(),
                stderr: String::new(),
                error: Some(format!("failed to spawn /bin/sh: {e}")),
            };
        }
    };

    let out_handle = child.stdout.take().map(read_stream_to_end);
    let err_handle = child.stderr.take().map(read_stream_to_end);

    let deadline = Instant::now() + timeout;
    let mut timed_out = false;
    let mut status_code: Option<i32> = None;
    let mut wait_err: Option<String> = None;

    loop {
        match child.try_wait() {
            Ok(Some(status)) => {
                status_code = status.code();
                break;
            }
            Ok(None) => {
                if Instant::now() >= deadline {
                    timed_out = true;
                    let _ = child.kill();
                    match child.wait() {
                        Ok(s) => status_code = s.code(),
                        Err(e) => wait_err = Some(format!("wait after kill failed: {e}")),
                    }
                    break;
                }
                thread::sleep(Duration::from_millis(10));
            }
            Err(e) => {
                wait_err = Some(format!("try_wait failed: {e}"));
                let _ = child.kill();
                let _ = child.wait();
                break;
            }
        }
    }

    let stdout = out_handle.and_then(|h| h.join().ok()).unwrap_or_default();
    let stderr = err_handle.and_then(|h| h.join().ok()).unwrap_or_default();

    Response {
        ok: !timed_out && wait_err.is_none() && status_code == Some(0),
        exit_code: status_code,
        timed_out,
        stdout,
        stderr,
        error: wait_err,
    }
}

fn is_allowed_command(cmd: &str) -> bool {
    const ALLOWED: &[&str] = &[
        "nerdctl --version && nerdctl info",
        "nerdctl version",
        "nerdctl info",
        "nerdctl ps",
        "nerdctl images",
    ];
    ALLOWED.contains(&cmd.trim())
}

fn handle_client(fd: OwnedFd) -> Result<()> {
    let mut file = std::fs::File::from(fd);
    let mut line = String::new();

    let mut reader = BufReader::new(file.try_clone()?);
    let mut limited = reader.by_ref().take(MAX_LINE_BYTES as u64);
    let n = limited.read_line(&mut line).context("failed reading request line")?;
    if n == 0 {
        return Ok(());
    }

    let trimmed = line.trim();
    if trimmed.is_empty() {
        return Ok(());
    }

    let (cmd, timeout_ms) = if trimmed.starts_with('{') {
        match serde_json::from_str::<Request>(trimmed) {
            Ok(Request::Structured { cmd, timeout_ms }) => (cmd, timeout_ms),
            Ok(Request::Plain(c)) => (c, DEFAULT_TIMEOUT_MS),
            Err(e) => {
                let resp = Response {
                    ok: false,
                    exit_code: None,
                    timed_out: false,
                    stdout: String::new(),
                    stderr: String::new(),
                    error: Some(format!("invalid json request: {e}")),
                };
                let mut payload = serde_json::to_string(&resp)?;
                payload.push('\n');
                file.write_all(payload.as_bytes())?;
                return Ok(());
            }
        }
    } else {
        (trimmed.to_string(), DEFAULT_TIMEOUT_MS)
    };

    if cmd.trim().is_empty() {
        let resp = Response {
            ok: false,
            exit_code: None,
            timed_out: false,
            stdout: String::new(),
            stderr: String::new(),
            error: Some("empty command".to_string()),
        };
        let mut payload = serde_json::to_string(&resp)?;
        payload.push('\n');
        file.write_all(payload.as_bytes())?;
        return Ok(());
    }

    if !is_allowed_command(&cmd) {
        let resp = Response {
            ok: false,
            exit_code: None,
            timed_out: false,
            stdout: String::new(),
            stderr: String::new(),
            error: Some("command not allowed".to_string()),
        };
        let mut payload = serde_json::to_string(&resp)?;
        payload.push('\n');
        file.write_all(payload.as_bytes()).context("failed writing response")?;
        file.flush()?;
        return Ok(());
    }

    let resp = run_with_timeout(&cmd, Duration::from_millis(timeout_ms.max(1)));
    let mut payload = serde_json::to_string(&resp)?;
    payload.push('\n');
    file.write_all(payload.as_bytes()).context("failed writing response")?;
    file.flush()?;
    Ok(())
}

fn main() -> Result<()> {
    let port: u32 = std::env::args()
        .nth(1)
        .and_then(|s| s.parse().ok())
        .unwrap_or(DEFAULT_PORT);

    let listen_fd: OwnedFd = socket(
        AddressFamily::Vsock,
        SockType::Stream,
        SockFlag::empty(),
        None,
    )
    .context("failed to create AF_VSOCK socket")?;

    let _ = setsockopt(&listen_fd, ReuseAddr, &true);

    let addr = VsockAddr::new(VSOCK_CID_ANY, port);
    bind(listen_fd.as_raw_fd(), &addr)
        .with_context(|| format!("failed to bind AF_VSOCK port {port}"))?;

    let backlog = Backlog::new(32).context("invalid listen backlog")?;
    listen(&listen_fd, backlog).context("failed to listen on AF_VSOCK socket")?;
    eprintln!("wl-vsock-agent listening on AF_VSOCK cid=ANY port={port}");

    loop {
        match accept(listen_fd.as_raw_fd()) {
            Ok(raw_fd) => {
                // SAFETY: accept() returns a newly allocated, unowned file descriptor.
                let client_fd = unsafe { OwnedFd::from_raw_fd(raw_fd) };
                thread::spawn(move || {
                    if let Err(err) = handle_client(client_fd) {
                        eprintln!("client handler error: {err:#}");
                    }
                });
            }
            Err(nix::errno::Errno::EINTR) => continue,
            Err(e) => {
                let _ = close(listen_fd.as_raw_fd());
                drop(listen_fd);
                return Err(anyhow!("accept failed on vsock port {port}: {e}"));
            }
        }
    }
}
