# Stops the JAS server (and by default the tray launcher) started from this
# install folder (and only those), so their files can be replaced or removed.

param(
    [Parameter(Mandatory = $true)][string]$InstallDir,
    [switch]$ServerOnly
)

$serverExe = Join-Path $InstallDir 'jas.exe'
$launcherExe = Join-Path $InstallDir 'jas-launcher.exe'

if ($ServerOnly) {
    $procs = @(Get-Process -Name 'jas' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $serverExe })
} else {
    $procs = @(Get-Process -Name 'jas', 'jas-launcher' -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq $serverExe -or $_.Path -eq $launcherExe })
}

if ($procs.Count -gt 0) {
    $procs | Stop-Process -Force -ErrorAction SilentlyContinue
    $procs | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue
}
exit 0
