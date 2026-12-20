// JAS launcher: starts the JAS server if it is not running, then opens the portal.
//
//   jas-launcher.exe                 start JAS if needed, open the portal in the browser
//   jas-launcher.exe --background    start JAS if needed, do not open the browser
//                                    (used at Windows sign-in)
//   --quiet                          never show message boxes; report failure by exit code
//
// Layout (per-user install):
//   <install dir>\jas.exe, site\      next to this launcher
//   %LOCALAPPDATA%\JAS\jas.toml       config, database, IPAs
//   %LOCALAPPDATA%\JAS\logs\jas.log   server output
#![cfg_attr(windows, windows_subsystem = "windows")]

use std::env;
use std::fs::{self, OpenOptions};
use std::net::{SocketAddr, TcpStream};
use std::path::{Path, PathBuf};
use std::process::{self, Command, Stdio};
use std::time::Duration;

const DEFAULT_PORT: u16 = 8787;
const STARTUP_WAIT_SECS: u32 = 30;
#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x0800_0000;
#[cfg(windows)]
const CREATE_NEW_PROCESS_GROUP: u32 = 0x0000_0200;

fn data_dir() -> PathBuf {
    env::var_os("LOCALAPPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("."))
        .join("JAS")
}

/// Reads the port out of `bind = "host:port"` in jas.toml.
fn parse_bind_port(toml: &str) -> Option<u16> {
    toml.lines()
        .map(str::trim)
        .find(|l| l.starts_with("bind") && l[4..].trim_start().starts_with('='))
        .and_then(|l| l.split('"').nth(1))
        .and_then(|v| v.rsplit(':').next())
        .and_then(|p| p.parse().ok())
}

fn read_port(data: &Path) -> u16 {
    fs::read_to_string(data.join("jas.toml"))
        .ok()
        .and_then(|t| parse_bind_port(&t))
        .unwrap_or(DEFAULT_PORT)
}

fn is_up(port: u16) -> bool {
    let addr = SocketAddr::from(([127, 0, 0, 1], port));
    TcpStream::connect_timeout(&addr, Duration::from_secs(2)).is_ok()
}

fn wait_until_up(port: u16, secs: u32) -> bool {
    for i in 0..secs {
        if i > 0 {
            std::thread::sleep(Duration::from_secs(1));
        }
        if is_up(port) {
            return true;
        }
    }
    false
}

fn start_server(install: &Path, data: &Path) -> std::io::Result<()> {
    let logs = data.join("logs");
    fs::create_dir_all(&logs)?;
    let log_path = logs.join("jas.log");
    if fs::metadata(&log_path).map(|m| m.len() > 5_000_000).unwrap_or(false) {
        let _ = fs::rename(&log_path, logs.join("jas.old.log"));
    }
    let log = OpenOptions::new().create(true).append(true).open(&log_path)?;
    let log_err = log.try_clone()?;

    let mut cmd = Command::new(install.join("jas.exe"));
    cmd.current_dir(data)
        .env("JAS_CONFIG", data.join("jas.toml"))
        .env("LEPTOS_OUTPUT_NAME", "jas")
        .env("LEPTOS_SITE_ROOT", install.join("site"))
        .env("LEPTOS_SITE_PKG_DIR", "pkg")
        .env("LEPTOS_ENV", "PROD")
        .stdin(Stdio::null())
        .stdout(Stdio::from(log))
        .stderr(Stdio::from(log_err));
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        cmd.creation_flags(CREATE_NO_WINDOW | CREATE_NEW_PROCESS_GROUP);
    }
    cmd.spawn().map(|_| ())
}

fn hidden(program: &str, args: &[&str]) -> Command {
    let mut cmd = Command::new(program);
    cmd.args(args);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        cmd.creation_flags(CREATE_NO_WINDOW);
    }
    cmd
}

fn show_error(message: &str) {
    let script = format!(
        "Add-Type -AssemblyName System.Windows.Forms; \
         [void][System.Windows.Forms.MessageBox]::Show('{}', 'JAS', 'OK', 'Warning')",
        message.replace('\'', "''")
    );
    let _ = hidden(
        "powershell.exe",
        &["-NoProfile", "-NonInteractive", "-Command", &script],
    )
    .status();
}

fn fail(quiet: bool, message: &str) -> ! {
    if !quiet {
        show_error(message);
    }
    process::exit(1);
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let background = args.iter().any(|a| a == "--background");
    let quiet = args.iter().any(|a| a == "--quiet");

    let install = env::current_exe()
        .ok()
        .and_then(|p| p.parent().map(Path::to_path_buf))
        .unwrap_or_else(|| PathBuf::from("."));
    let data = data_dir();
    let port = read_port(&data);

    if !is_up(port) {
        if let Err(e) = start_server(&install, &data) {
            fail(quiet, &format!("JAS could not be started: {e}"));
        }
    }

    if !wait_until_up(port, STARTUP_WAIT_SECS) {
        fail(
            quiet,
            &format!(
                "JAS did not start listening on port {port}.\n\n\
                 Check the log at {}\\logs\\jas.log. If another program uses that port, \
                 change bind in {}\\jas.toml.",
                data.display(),
                data.display()
            ),
        );
    }

    if !background {
        let url = format!("http://localhost:{port}/");
        let _ = hidden("cmd.exe", &["/c", "start", "", &url]).spawn();
    }
}

#[cfg(test)]
mod tests {
    use super::parse_bind_port;

    #[test]
    fn reads_port_from_bind_line() {
        let toml = "[server]\nbind = \"127.0.0.1:8788\"\nlog_level = \"info\"\n";
        assert_eq!(parse_bind_port(toml), Some(8788));
    }

    #[test]
    fn handles_all_interfaces_and_spacing() {
        assert_eq!(parse_bind_port("  bind=\"0.0.0.0:9000\""), Some(9000));
    }

    #[test]
    fn ignores_missing_or_other_keys() {
        assert_eq!(parse_bind_port("[server]\nlog_level = \"info\"\n"), None);
        assert_eq!(parse_bind_port("binder = \"x:1\""), None);
    }
}
