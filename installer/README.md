# JAS Windows installer

A standard Setup wizard for running JAS natively on Windows 11 (x64), built with
[Inno Setup](https://jrsoftware.org/isinfo.php). JAS is installed as a Windows
service (via [WinSW](https://github.com/winsw/winsw)) that starts automatically
and restarts if it crashes.

## What the wizard does

- Installs `jas.exe` and the web assets to `C:\Program Files\JAS`.
- Asks for the portal **port (default 8787)** and tests that Windows lets JAS
  listen on it before installing. If the port is taken or reserved (Hyper-V, WSL
  and Docker reserve ranges), it tells you to pick another one instead of
  failing at first launch.
- Writes `C:\ProgramData\JAS\jas.toml` with that port, absolute paths for the
  database and IPA folder, and a freshly generated secret key. Upgrades keep the
  existing file and key and only update the port.
- Locks `C:\ProgramData\JAS` to SYSTEM and Administrators (it holds the key).
- Optionally lets other devices on your network open the portal. This is **off by
  default** because the portal has no password. When on, it binds `0.0.0.0` and
  adds Windows Firewall rules for private and domain networks only.
- Adds a **JAS Portal** shortcut (Start Menu, optional desktop icon). It runs `jas-launcher.exe`, a tiny program that reads the port from the registry and opens the portal in your default browser, or shows a message if the service is not running. Also adds Start Menu shortcuts for the data folder and logs.

Open the portal at `http://localhost:8787/` (or the port you chose).

## Silent install

```
JAS-Setup-0.1.0-x64.exe /VERYSILENT /PORT=8787 /LAN=0
```

## Files and logs

| Path | Contents |
| --- | --- |
| `C:\Program Files\JAS` | program files, WinSW service wrapper |
| `C:\ProgramData\JAS\jas.toml` | configuration and secret key |
| `C:\ProgramData\JAS\jas.db`, `ipas\` | database and stored IPAs |
| `C:\ProgramData\JAS\logs` | service output logs |

Manage the service with `services.msc` (name: **JAS**) or
`net stop JAS` / `net start JAS` from an elevated prompt.

To change the port later, edit `bind` in `jas.toml`, update any firewall rule,
and restart the service (or just re-run the installer).

## Uninstall

Use Settings > Apps. The uninstaller stops and removes the service and firewall
rules, then asks whether to also delete the data folder (default: keep).

## Building

CI: run the **Windows installer** workflow (Actions tab), or push a tag like
`v0.1.0` to also attach the installer to a GitHub release. The installer is
uploaded as the `JAS-Setup-Windows-x64` artifact.

To skip recompiling JAS, first let the **Build** workflow finish, then start **Windows installer** with its run ID (the number in the run URL) in the `jas_run_id` box. It reuses that run's `jas-Windows-X64` artifact and only builds the launcher and wizard (a couple of minutes).

Locally on Windows, after `cargo leptos build --release`:

```powershell
mkdir dist\target, installer\stage
cargo build --release --manifest-path installer\launcher\Cargo.toml
copy installer\launcher\target\release\jas-launcher.exe installer\stage\
copy target\release\jas.exe dist\
xcopy /E /I target\site dist\target\site
Invoke-WebRequest https://github.com/winsw/winsw/releases/download/v2.12.0/WinSW-x64.exe -OutFile installer\stage\jas-service.exe
iscc installer\jas.iss /DAppVersion=0.1.0
```

Output: `dist-installer\JAS-Setup-0.1.0-x64.exe`.

## Notes

- Upstream JAS is licensed MIT for non-commercial use; commercial use needs the
  author's written permission (see `license.txt`, shown in the wizard).
- The workflow prints WinSW's SHA256 so you can pin it via `WINSW_SHA256`.
