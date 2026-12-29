use libc::{
    bind, c_int, c_void, listen, setsockopt, sockaddr, socklen_t, socket, AF_VSOCK, SOCK_STREAM,
    SOL_SOCKET, SO_REUSEADDR, VMADDR_CID_ANY,
};
use serde::{Deserialize, Serialize};
use std::io::{BufRead, BufReader, ErrorKind, Read, Write};
use std::mem::{size_of, zeroed};
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd, RawFd};
use std::process::{Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

const VSOCK_PORT: u32 = 1024;

struct VsockStream(OwnedFd);

impl VsockStream {
    fn try_clone_writer(&self) -> std::io::Result<VsockStream> {
        let dup_fd = unsafe { libc::dup(self.0.as_raw_fd()) };
        if dup_fd < 0 {
            return Err(std::io::Error::last_os_error());
        }
        Ok(VsockStream(unsafe { OwnedFd::from_raw_fd(dup_fd) }))
    }
}

impl AsRawFd for VsockStream {
    fn as_raw_fd(&self) -> RawFd {
        self.0.as_raw_fd()
    }
}

impl Read for VsockStream {
    fn read(&mut self, buf: &mut [u8]) -> std::io::Result<usize> {
        loop {
            let n = unsafe {
                libc::read(
                    self.0.as_raw_fd(),
                    buf.as_mut_ptr().cast::<libc::c_void>(),
                    buf.len(),
                )
            };
            if n >= 0 {
                return Ok(n as usize);
            }
            let err = std::io::Error::last_os_error();
            if err.kind() != ErrorKind::Interrupted {
                return Err(err);
            }
        }
    }
}

impl Write for VsockStream {
    fn write(&mut self, buf: &[u8]) -> std::io::Result<usize> {
        loop {
            let n = unsafe {
                libc::write(
                    self.0.as_raw_fd(),
                    buf.as_ptr().cast::<libc::c_void>(),
                    buf.len(),
                )
            };
            if n >= 0 {
                return Ok(n as usize);
            }
            let err = std::io::Error::last_os_error();
            if err.kind() != ErrorKind::Interrupted {
                return Err(err);
            }
        }
    }

    fn flush(&mut self) -> std::io::Result<()> {
        Ok(())
    }
}
const MAX_LINE_BYTES: usize = 65_536;
const DEFAULT_TIMEOUT_MS: u64 = 10_000;
const ALLOWED_SUBCOMMANDS: &[&str] = &["ps", "images", "info", "version", "inspect"];

#[repr(C)]
#[derive(Clone, Copy)]
struct SockAddrVm {
    svm_family: u16,
    svm_reserved1: u16,
    svm_port: u32,
    svm_cid: u32,
    svm_flags: u8,
    svm_zero: [u8; 3],
}

#[derive(Deserialize)]
struct RequestEnvelope {
    version: u32,
    request_id: String,
    op: String,
    #[serde(default)]
    args: Vec<String>,
    timeout_ms: Option<u64>,
}

#[derive(Serialize)]
struct ResponseEnvelope {
    request_id: String,
    ok: bool,
    exit_code: Option<i32>,
    timed_out: bool,
    stdout: String,
    stderr: String,
    error: Option<String>,
}

fn bind_vsock_listener(port: u32) -> std::io::Result<OwnedFd> {
    let raw_fd = unsafe { socket(AF_VSOCK, SOCK_STREAM, 0) };
    if raw_fd < 0 {
        return Err(std::io::Error::last_os_error());
    }
    let fd = unsafe { OwnedFd::from_raw_fd(raw_fd) };

    let optval: c_int = 1;
    unsafe {
        setsockopt(
            fd.as_raw_fd(),
            SOL_SOCKET,
            SO_REUSEADDR,
            (&optval as *const c_int).cast::<c_void>(),
            size_of::<c_int>() as socklen_t,
        );
    }

    let mut addr: SockAddrVm = unsafe { zeroed() };
    addr.svm_family = AF_VSOCK as u16;
    addr.svm_cid = VMADDR_CID_ANY;
    addr.svm_port = port;

    let rc = unsafe {
        bind(
            fd.as_raw_fd(),
            (&addr as *const SockAddrVm).cast::<sockaddr>(),
            size_of::<SockAddrVm>() as socklen_t,
        )
    };
    if rc < 0 {
        return Err(std::io::Error::last_os_error());
    }

    let lrc = unsafe { listen(fd.as_raw_fd(), 16) };
    if lrc < 0 {
        return Err(std::io::Error::last_os_error());
    }

    Ok(fd)
}

fn validate_args(op: &str, args: &[String]) -> Result<(), String> {
    if op != "nerdctl" {
        return Err(format!("unsupported op: {op}"));
    }
    let sub = args.first().map(String::as_str).ok_or("missing subcommand")?;
    if !ALLOWED_SUBCOMMANDS.contains(&sub) {
        return Err(format!("disallowed nerdctl subcommand: {sub}"));
    }
    for arg in args {
        if arg.is_empty() || arg.len() > 256 || arg.contains('\0') || arg.contains("..") {
            return Err("invalid argument bounds or path traversal".to_string());
        }
        if arg.chars().any(|c| matches!(c, ';' | '&' | '|' | '`' | '$' | '<' | '>' | '\n' | '\r')) {
            return Err("disallowed shell metacharacter in argument".to_string());
        }
    }
    Ok(())
}

fn run_with_timeout(args: &[String], timeout: Duration) -> ResponseEnvelope {
    use std::io::{ErrorKind, Read};

    let request_id_placeholder = String::new();
    let mut child = match Command::new("nerdctl")
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
    {
        Ok(c) => c,
        Err(e) => {
            return ResponseEnvelope {
                request_id: request_id_placeholder,
                ok: false,
                exit_code: None,
                timed_out: false,
                stdout: String::new(),
                stderr: String::new(),
                error: Some(format!("spawn failed: {e}")),
            };
        }
    };

    fn drain_capped<R: Read + Send + 'static>(
        reader: R,
        cap: usize,
    ) -> thread::JoinHandle<std::io::Result<String>> {
        thread::spawn(move || {
            let mut buf = Vec::with_capacity(cap.min(8192));
            let mut limited = reader.take(cap as u64);
            limited.read_to_end(&mut buf)?;
            let mut rest = limited.into_inner();
            let mut sink = [0u8; 4096];
            let mut truncated = false;
            loop {
                match rest.read(&mut sink) {
                    Ok(0) => break,
                    Ok(_) => truncated = true,
                    Err(e) if e.kind() == ErrorKind::Interrupted => continue,
                    Err(e) => return Err(e),
                }
            }
            let mut text = String::from_utf8_lossy(&buf).into_owned();
            if truncated {
                text.push_str("\n[truncated at 64 KiB]");
            }
            Ok(text)
        })
    }

    let out_handle = child.stdout.take().map(|r| drain_capped(r, MAX_LINE_BYTES));
    let err_handle = child.stderr.take().map(|r| drain_capped(r, MAX_LINE_BYTES));

    let join_streams = |oh: Option<thread::JoinHandle<std::io::Result<String>>>,
                        eh: Option<thread::JoinHandle<std::io::Result<String>>>|
     -> (String, String, Option<String>) {
        let mut errs = Vec::new();
        let stdout = match oh {
            Some(h) => match h.join() {
                Ok(Ok(s)) => s,
                Ok(Err(e)) => {
                    errs.push(format!("stdout read failed: {e}"));
                    String::new()
                }
                Err(_) => {
                    errs.push("stdout reader panicked".to_string());
                    String::new()
                }
            },
            None => String::new(),
        };
        let stderr = match eh {
            Some(h) => match h.join() {
                Ok(Ok(s)) => s,
                Ok(Err(e)) => {
                    errs.push(format!("stderr read failed: {e}"));
                    String::new()
                }
                Err(_) => {
                    errs.push("stderr reader panicked".to_string());
                    String::new()
                }
            },
            None => String::new(),
        };
        let err = if errs.is_empty() {
            None
        } else {
            Some(errs.join("; "))
        };
        (stdout, stderr, err)
    };

    let deadline = Instant::now() + timeout;
    loop {
        match child.try_wait() {
            Ok(Some(status)) => {
                let (stdout, stderr, stream_err) = join_streams(out_handle, err_handle);
                return ResponseEnvelope {
                    request_id: request_id_placeholder,
                    ok: status.success() && stream_err.is_none(),
                    exit_code: status.code(),
                    timed_out: false,
                    stdout,
                    stderr,
                    error: stream_err,
                };
            }
            Ok(None) => {
                if Instant::now() >= deadline {
                    let _ = child.kill();
                    let _ = child.wait();
                    let (stdout, stderr, _) = join_streams(out_handle, err_handle);
                    return ResponseEnvelope {
                        request_id: request_id_placeholder,
                        ok: false,
                        exit_code: None,
                        timed_out: true,
                        stdout,
                        stderr,
                        error: Some("command timed out".to_string()),
                    };
                }
                thread::sleep(Duration::from_millis(25));
            }
            Err(e) => {
                let _ = child.kill();
                let _ = child.wait();
                let (stdout, stderr, _) = join_streams(out_handle, err_handle);
                return ResponseEnvelope {
                    request_id: request_id_placeholder,
                    ok: false,
                    exit_code: None,
                    timed_out: false,
                    stdout,
                    stderr,
                    error: Some(format!("wait failed: {e}")),
                };
            }
        }
    }
}

fn handle_client(mut stream: VsockStream) {
    let mut writer = match stream.try_clone_writer() {
        Ok(w) => w,
        Err(_) => return,
    };
    let mut reader = BufReader::new(&mut stream);
    let mut buf = Vec::with_capacity(1024);

    loop {
        buf.clear();
        let read_res = reader.by_ref().take((MAX_LINE_BYTES + 1) as u64).read_until(b'\n', &mut buf);
        let _n = match read_res {
            Ok(0) => break,
            Ok(n) => n,
            Err(e) if e.kind() == ErrorKind::Interrupted => continue,
            Err(_) => break,
        };

        if buf.len() > MAX_LINE_BYTES {
            let resp = ResponseEnvelope {
                request_id: String::new(),
                ok: false,
                exit_code: None,
                timed_out: false,
                stdout: String::new(),
                stderr: String::new(),
                error: Some("frame exceeds 64 KiB cap".to_string()),
            };
            let _ = serde_json::to_writer(&mut writer, &resp);
            let _ = writer.write_all(b"\n");
            break;
        }

        let req: RequestEnvelope = match serde_json::from_slice(&buf) {
            Ok(r) => r,
            Err(e) => {
                let resp = ResponseEnvelope {
                    request_id: String::new(),
                    ok: false,
                    exit_code: None,
                    timed_out: false,
                    stdout: String::new(),
                    stderr: String::new(),
                    error: Some(format!("invalid envelope: {e}")),
                };
                let _ = serde_json::to_writer(&mut writer, &resp);
                let _ = writer.write_all(b"\n");
                continue;
            }
        };

        let resp = if req.version != 1 {
            ResponseEnvelope {
                request_id: req.request_id.clone(),
                ok: false,
                exit_code: None,
                timed_out: false,
                stdout: String::new(),
                stderr: String::new(),
                error: Some(format!("unsupported envelope version: {}", req.version)),
            }
        } else if let Err(msg) = validate_args(&req.op, &req.args) {
            ResponseEnvelope {
                request_id: req.request_id.clone(),
                ok: false,
                exit_code: None,
                timed_out: false,
                stdout: String::new(),
                stderr: String::new(),
                error: Some(msg),
            }
        } else {
            let timeout = Duration::from_millis(req.timeout_ms.unwrap_or(DEFAULT_TIMEOUT_MS).min(60_000));
            let mut out = run_with_timeout(&req.args, timeout);
            out.request_id = req.request_id;
            out
        };

        if serde_json::to_writer(&mut writer, &resp).is_err() || writer.write_all(b"\n").is_err() {
            break;
        }
        let _ = writer.flush();
    }
}

fn main() -> std::io::Result<()> {
    let port: u32 = std::env::args()
        .nth(1)
        .and_then(|s| s.parse().ok())
        .unwrap_or(VSOCK_PORT);

    let listener = bind_vsock_listener(port)?;
    eprintln!("wl-vsock-agent listening on AF_VSOCK port {port}");

    loop {
        let client_fd = unsafe { libc::accept(listener.as_raw_fd(), std::ptr::null_mut(), std::ptr::null_mut()) };
        if client_fd < 0 {
            let err = std::io::Error::last_os_error();
            if err.kind() == ErrorKind::Interrupted {
                continue;
            }
            return Err(err);
        }
        thread::spawn(move || {
            let owned = unsafe { OwnedFd::from_raw_fd(client_fd) };
            let stream = VsockStream(owned);
            handle_client(stream);
        });
    }
}
