# Writes or updates the JAS data folder and jas.toml.
#
# - First install: creates jas.toml with the chosen bind address, absolute data
#   paths and a freshly generated 32-byte secret key.
# - Upgrade: leaves the existing file (and its secret key) alone and only
#   updates the `bind` line, so the database stays decryptable.
#
# The data folder is locked down to SYSTEM and Administrators because it holds
# the secret key, the encrypted Apple ID sessions and the stored IPAs.

param(
    [Parameter(Mandatory = $true)][ValidateRange(1, 65535)][int]$Port,
    [Parameter(Mandatory = $true)][ValidateSet('0', '1')][string]$AllowLan,
    [Parameter(Mandatory = $true)][string]$DataDir
)

$ErrorActionPreference = 'Stop'

New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $DataDir 'ipas') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $DataDir 'logs') | Out-Null

$bindHost = if ($AllowLan -eq '1') { '0.0.0.0' } else { '127.0.0.1' }
$bind = '{0}:{1}' -f $bindHost, $Port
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
    $raw = [System.IO.File]::ReadAllText($tomlPath)
    $updated = [regex]::Replace($raw, '(?m)^\s*bind\s*=.*$', ('bind = "{0}"' -f $bind))
    if ($updated -ne $raw) {
        [System.IO.File]::WriteAllText($tomlPath, $updated, $utf8NoBom)
    }
}

# S-1-5-18 = SYSTEM, S-1-5-32-544 = Administrators (locale independent).
& icacls.exe $DataDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "icacls failed with exit code $LASTEXITCODE"
}
