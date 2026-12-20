// Opens the JAS web portal in the default browser.
//
// The installer records the chosen port in HKLM\Software\JAS\Port; this reads it
// (falling back to 8787), waits briefly for the service to answer, then opens
// http://localhost:<port>/. No console window is shown.
#![cfg_attr(windows, windows_subsystem = "windows")]

use std::net::{SocketAddr, TcpStream};
use std::process::Command;
use std::time::Duration;

const DEFAULT_PORT: u16 = 8787;
#[cfg(windows)]
const CREATE_NO_WINDOW: u32 = 0x0800_0000;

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

/// Parses `reg query` output such as `    Port    REG_SZ    8787`.
fn parse_port(output: &str) -> Option<u16> {
    output
        .lines()
        .find(|l| l.trim_start().starts_with("Port"))
        .and_then(|l| l.split_whitespace().last())
        .and_then(|v| v.parse::<u16>().ok())
        .filter(|p| *p >= 1024)
}

fn read_port() -> u16 {
    hidden("reg", &["query", r"HKLM\Software\JAS", "/v", "Port"])
        .output()
        .ok()
        .and_then(|o| parse_port(&String::from_utf8_lossy(&o.stdout)))
        .unwrap_or(DEFAULT_PORT)
}

fn is_up(port: u16) -> bool {
    let addr = SocketAddr::from(([127, 0, 0, 1], port));
    TcpStream::connect_timeout(&addr, Duration::from_secs(2)).is_ok()
}

fn show_error(port: u16) {
    let text = format!(
        "JAS is not responding on port {port}.\n\n\
         Open Services (services.msc) and make sure the \"JAS\" service is running. \
         Logs are in C:\\ProgramData\\JAS\\logs (Administrators only)."
    );
    let script = format!(
        "Add-Type -AssemblyName System.Windows.Forms; \
         [void][System.Windows.Forms.MessageBox]::Show('{}', 'JAS', 'OK', 'Warning')",
        text.replace('\'', "''")
    );
    let _ = hidden(
        "powershell.exe",
        &["-NoProfile", "-NonInteractive", "-Command", &script],
    )
    .status();
}

fn main() {
    let port = read_port();

    // The service starts a few seconds after boot, so retry for ~10s.
    let up = (0..5).any(|i| {
        if i > 0 {
            std::thread::sleep(Duration::from_secs(1));
        }
        is_up(port)
    });

    if !up {
        show_error(port);
        return;
    }

    let url = format!("http://localhost:{port}/");
    let _ = hidden("cmd.exe", &["/c", "start", "", &url]).spawn();
}

#[cfg(test)]
mod tests {
    use super::parse_port;

    #[test]
    fn parses_reg_output() {
        let out = "\r\nHKEY_LOCAL_MACHINE\\Software\\JAS\r\n    Port    REG_SZ    8788\r\n\r\n";
        assert_eq!(parse_port(out), Some(8788));
    }

    #[test]
    fn rejects_garbage() {
        assert_eq!(parse_port("ERROR: The system was unable to find the specified registry key"), None);
        assert_eq!(parse_port("    Port    REG_SZ    80"), None);
    }
}
