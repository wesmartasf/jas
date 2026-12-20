# Writes or updates the JAS data folder and jas.toml (per-user install).
#
# - First install: creates jas.toml listening on 127.0.0.1:<Port>, with absolute
#   data paths and a freshly generated 32-byte secret key.
# - Upgrade: leaves the existing file (and its secret key) alone and only
#   updates the port, so the database stays decryptable.

param(
    [Parameter(Mandatory = $true)][ValidateRange(1, 65535)][int]$Port,
    [Parameter(Mandatory = $true)][string]$DataDir
)

$ErrorActionPreference = 'Stop'

New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $DataDir 'ipas') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $DataDir 'logs') | Out-Null

$tomlPath = Join-Path $DataDir 'jas.toml'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path -LiteralPath $tomlPath)) {
    $bytes = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($bytes)
    $rng.Dispose()
    $key = -join ($bytes | ForEach-Object { $_.ToString('x2') })

    # Forward slashes keep the TOML and the SQLite path free of escaping issues;
    # Windows accepts them everywhere.
    $root = $DataDir.TrimEnd('\').Replace('\', '/')
    $bind = '127.0.0.1:{0}' -f $Port

    $toml = @"
[server]
bind = "$bind"
log_level = "info"

[storage]
database_path = "$root/jas.db"
ipa_dir = "$root/ipas"

[scheduler]
interval_hours = 2
refresh_window_days = 3
worker_threads = 2

[security]
# Encrypts stored private keys and Apple ID session tokens.
# Do not change or delete this after first run, or existing data cannot be decrypted.
secret_key = "$key"

[discovery]
mdns_enabled = true
mdns_interface = ""
"@
    [System.IO.File]::WriteAllText($tomlPath, $toml, $utf8NoBom)
}
else {
    # Change only the port; keep whatever host the user configured.
    $raw = [System.IO.File]::ReadAllText($tomlPath)
    $updated = [regex]::Replace($raw, '(?m)^(\s*bind\s*=\s*"[^"]*:)\d+(")', ('${1}' + $Port + '${2}'))
    if ($updated -ne $raw) {
        [System.IO.File]::WriteAllText($tomlPath, $updated, $utf8NoBom)
    }
}
