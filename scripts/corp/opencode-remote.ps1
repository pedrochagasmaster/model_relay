#Requires -Version 5.1
<#
.SYNOPSIS
    Run local OpenCode with provider traffic routed through the remote machine.

.DESCRIPTION
    This keeps the workspace on the corporate machine. It does not use
    `opencode attach`, because attach uses the remote server filesystem.
#>

[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    $RemainingArgs,

    [Parameter(HelpMessage = "Remote network proxy URL forwarded to localhost")]
    [string]$ProxyUrl = "http://127.0.0.1:8888"
)

$ErrorActionPreference = "Stop"

$opencode = Get-Command opencode -ErrorAction SilentlyContinue
if ($null -eq $opencode) {
    Write-Host "ERROR: OpenCode CLI not found in PATH." -ForegroundColor Red
    exit 1
}

$uri = [Uri]$ProxyUrl
$socket = New-Object System.Net.Sockets.TcpClient
try {
    $connect = $socket.BeginConnect($uri.Host, $uri.Port, $null, $null)
    $wait = $connect.AsyncWaitHandle.WaitOne(1000, $false)
    if (-not $wait) {
        throw "Proxy is not reachable at $ProxyUrl"
    }
    $socket.EndConnect($connect)
} finally {
    $socket.Close()
}

$env:HTTPS_PROXY = $ProxyUrl
$env:HTTP_PROXY = $ProxyUrl
$env:ALL_PROXY = $ProxyUrl
Remove-Item Env:NO_PROXY -ErrorAction SilentlyContinue

Remove-Item Env:OPENCODE_API_URL -ErrorAction SilentlyContinue
Remove-Item Env:OPENCODE_MODELS_URL -ErrorAction SilentlyContinue

Write-Host "[OpenCode Remote] Proxy: $ProxyUrl" -ForegroundColor Gray
Write-Host "[OpenCode Remote] Local:  $(Get-Item ".").FullName" -ForegroundColor Gray

& opencode @RemainingArgs
