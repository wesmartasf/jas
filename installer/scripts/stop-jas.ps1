# Stops the JAS server that was started from this install folder (and only that
# one), so its files can be replaced or removed.

param(
    [Parameter(Mandatory = $true)][string]$InstallDir
)

$exe = Join-Path $InstallDir 'jas.exe'
$procs = @(Get-Process -Name jas -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe })
if ($procs.Count -gt 0) {
    $procs | Stop-Process -Force -ErrorAction SilentlyContinue
    $procs | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue
}
exit 0
