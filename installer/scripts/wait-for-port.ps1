# Exit code 0 once something accepts connections on 127.0.0.1:<Port>, 1 on timeout.

param(
    [Parameter(Mandatory = $true)][int]$Port,
    [int]$TimeoutSec = 30
)

$deadline = (Get-Date).AddSeconds($TimeoutSec)
while ((Get-Date) -lt $deadline) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect('127.0.0.1', $Port)
        $client.Close()
        exit 0
    }
    catch {
        Start-Sleep -Seconds 1
    }
    finally {
        $client.Dispose()
    }
}
exit 1
