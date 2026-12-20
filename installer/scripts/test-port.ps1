# Exit code 0 if this machine can listen on the address and port, 1 if not.
# A real bind attempt catches both "already in use" and the port ranges that
# Windows reserves for Hyper-V / WSL / Docker, which a netstat check misses.

param(
    [Parameter(Mandatory = $true)][int]$Port,
    [string]$BindAddress = '0.0.0.0'
)

try {
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Parse($BindAddress), $Port)
    $listener.Start()
    $listener.Stop()
    exit 0
}
catch {
    exit 1
}
