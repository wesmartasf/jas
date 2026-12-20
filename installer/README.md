# JAS Windows installer

A standard Setup wizard for running JAS natively on Windows 11 (x64), built with
[Inno Setup](https://jrsoftware.org/isinfo.php). It is a **per-user install**: no
administrator prompt, and everything lives inside a single folder:
**`%LOCALAPPDATA%\Programs\JAS`**.

## What the wizard does

- Installs `jas.exe`, the web assets, the icon and the launcher to
  `%LOCALAPPDATA%\Programs\JAS` (usually `C:\Users\<you>\AppData\Local\Programs\JAS`).
- Stores all data, config, database, stored IPAs, and logs in
  `%LOCALAPPDATA%\Programs\JAS\data`.
- Asks for the portal **port (default 8787)** and tests that Windows lets JAS
  listen on it before installing. If the port is taken or reserved (Hyper-V, WSL
  and Docker reserve ranges), it asks you to pick another one instead of failing
  at first launch.
- Writes `%LOCALAPPDATA%\Programs\JAS\data\jas.toml` with that port, absolute paths for the
  database and IPA folder, and a freshly generated secret key. Upgrades keep the
  existing file and key and only update the port.
- Listens on `127.0.0.1` only. The portal has no password, so it is reachable
  only from this PC. To open it to your network, change `bind` to `0.0.0.0:<port>`
  in `jas.toml` and allow `jas.exe` through Windows Firewall.
- Adds a single **JAS** shortcut directly in the Start Menu (no folder), an
  optional desktop icon, and optionally starts JAS every time you sign in to
  Windows.

## How JAS runs

There is no Windows service. `jas-launcher.exe` starts `jas.exe` hidden, as you,
with the right config and asset paths, and writes its output to
`%LOCALAPPDATA%\Programs\JAS\data\logs\jas.log`. It also starts a lightweight system tray icon
(`jas-launcher.exe --tray`) in the notification area:

- **Double-click** the tray icon (or right-click > **Open JAS portal**) to open
  `http://127.0.0.1:<port>/` in your browser.
- **Right-click > Stop JAS and exit** to stop the JAS server immediately and
  remove the tray icon.

The **JAS** shortcut starts JAS (and the tray icon) if it is not running and
opens `http://127.0.0.1:<port>/` in your browser. At sign-in the same launcher
runs with `--background` (no browser).

Because JAS runs as you, it only runs while you are signed in. It will not
refresh apps while the PC is restarting with nobody signed in.

Open the portal at `http://127.0.0.1:8787/` (or the port you chose).

## Silent install

```
JAS-installer-x86_64.exe /VERYSILENT /PORT=8787
```

## Files and logs

| Path | Contents |
| --- | --- |
| `%LOCALAPPDATA%\Programs\JAS` | program files, launcher, icon |
| `%LOCALAPPDATA%\Programs\JAS\data\jas.toml` | configuration and secret key |
| `%LOCALAPPDATA%\Programs\JAS\data\jas.db`, `ipas\` | database and stored IPAs |
| `%LOCALAPPDATA%\Programs\JAS\data\logs\jas.log` | server output |

To change the port later, edit `bind` in `jas.toml` and restart JAS (use
**Stop JAS and exit** from the tray icon, then open the JAS shortcut), or
re-run the installer.

## Uninstall

Use Settings > Apps. The uninstaller stops JAS and its tray icon, removes the
sign-in entry and program files, then asks whether to also delete `data\`
(default: keep).

## Building

CI: pushing commits triggers the **Windows installer** workflow (or run it manually
from the Actions tab). Pushing a tag like `v0.1.0` also attaches the installer to a
GitHub release. The installer is uploaded as the `JAS-Setup-Windows-x64` artifact
(a zip containing `JAS-installer-x86_64.exe`).

To skip recompiling JAS, first let the **Build** workflow finish, then start
**Windows installer** with its run ID (the number in the run URL) in the
`jas_run_id` box, and `jas_repo` if the run belongs to another repository
(e.g. `jkcoxson/jas`). It reuses that run's `jas-Windows-X64` artifact and only
builds the launcher and wizard (a couple of minutes).

Locally on Windows, after `cargo leptos build --release`:

```powershell
mkdir dist\target, installer\stage
cargo build --release --manifest-path installer\launcher\Cargo.toml
copy installer\launcher\target\release\jas-launcher.exe installer\stage\
copy target\release\jas.exe dist\
xcopy /E /I target\site dist\target\site
iscc installer\jas.iss /DAppVersion=0.1.0
```

Output: `dist-installer\JAS-installer-x86_64.exe`.

## Notes

- Upstream JAS is licensed MIT for non-commercial use; commercial use needs the
  author's written permission (see `license.txt`, shown in the wizard).
