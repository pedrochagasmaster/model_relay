#Requires -Version 5.1
<#
.SYNOPSIS
    Verifica ambiente do notebook corporativo

.DESCRIPTION
    Script de diagnóstico para Windows corporativo.
    Verifica PowerShell, Tailscale, SSH e capacidade de conexão.

.EXAMPLE
    .\check-corp-env.ps1
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "model_relay :: Corporate Environment Check" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# -----------------------------------------------------------------------------
# PowerShell
# -----------------------------------------------------------------------------
Write-Host "[1/7] PowerShell" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray
Write-Host "Version:    $($PSVersionTable.PSVersion)"
Write-Host "Edition:    $($PSVersionTable.PSEdition)"
Write-Host "Platform:   $($PSVersionTable.Platform)"
Write-Host ""

# -----------------------------------------------------------------------------
# Sistema Operacional
# -----------------------------------------------------------------------------
Write-Host "[2/7] Sistema Operacional" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray

try {
    $osInfo = Get-CimInstance Win32_OperatingSystem
    Write-Host "OS:         $($osInfo.Caption)"
    Write-Host "Version:    $($osInfo.Version)"
    Write-Host "Build:      $($osInfo.BuildNumber)"
} catch {
    Write-Host "OS:         (não foi possível detectar)"
}
Write-Host ""

# -----------------------------------------------------------------------------
# Tailscale
# -----------------------------------------------------------------------------
Write-Host "[3/7] Tailscale" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray

$tailscale = Get-Command tailscale -ErrorAction SilentlyContinue
if ($null -ne $tailscale) {
    Write-Host "Installed:  YES" -ForegroundColor Green
    Write-Host "Path:       $($tailscale.Source)"

    try {
        $version = & tailscale version 2>$null | Select-Object -First 1
        Write-Host "Version:    $version"
    } catch {
        Write-Host "Version:    (erro ao verificar)"
    }

    Write-Host ""
    Write-Host "Status:"
    try {
        $status = & tailscale status 2>$null
        if ($status) {
            $status | ForEach-Object { Write-Host "  $_" }
        } else {
            Write-Host "  (sem saída - possivelmente não conectado)" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  (erro: possivelmente não conectado)" -ForegroundColor Yellow
    }

    Write-Host ""
    Write-Host "Tailnet IPv4:"
    try {
        $ip = & tailscale ip -4 2>$null | Select-Object -First 1
        if ($ip) {
            Write-Host "  $ip"
        } else {
            Write-Host "  (não disponível)" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  (erro ao obter IP)" -ForegroundColor Red
    }
} else {
    Write-Host "Installed:  NO" -ForegroundColor Red
    Write-Host "Install:    https://tailscale.com/download/windows"
    Write-Host "            ou: winget install tailscale"
}
Write-Host ""

# -----------------------------------------------------------------------------
# SSH Client
# -----------------------------------------------------------------------------
Write-Host "[4/7] SSH Client" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray

$ssh = Get-Command ssh -ErrorAction SilentlyContinue
if ($null -ne $ssh) {
    Write-Host "Installed:  YES" -ForegroundColor Green
    try {
        $sshVersion = & ssh -V 2>&1
        Write-Host "Version:    $sshVersion"
    } catch {
        Write-Host "Version:    (disponível)"
    }
} else {
    Write-Host "Installed:  NO" -ForegroundColor Yellow
    Write-Host "Install:    Configurações > Aplicativos > Recursos opcionais > OpenSSH Client"
}
Write-Host ""

# -----------------------------------------------------------------------------
# Navegador
# -----------------------------------------------------------------------------
Write-Host "[5/7] Navegador" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray

$chrome = Get-Command chrome -ErrorAction SilentlyContinue
$edge = Get-Command msedge -ErrorAction SilentlyContinue
$firefox = Get-Command firefox -ErrorAction SilentlyContinue

if ($null -ne $edge) {
    Write-Host "Default:    Microsoft Edge" -ForegroundColor Green
    Write-Host "Path:       $($edge.Source)"
} elseif ($null -ne $chrome) {
    Write-Host "Default:    Google Chrome" -ForegroundColor Green
    Write-Host "Path:       $($chrome.Source)"
} elseif ($null -ne $firefox) {
    Write-Host "Default:    Firefox" -ForegroundColor Green
    Write-Host "Path:       $($firefox.Source)"
} else {
    Write-Host "Browser:    (não detectado no PATH)" -ForegroundColor Yellow
}
Write-Host ""

# -----------------------------------------------------------------------------
# Variáveis de Ambiente
# -----------------------------------------------------------------------------
Write-Host "[6/7] Variáveis de Ambiente" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray

$envVars = @(
    "MODEL_RELAY_SERVER_HOST",
    "MODEL_RELAY_SERVER_PORT",
    "MODEL_RELAY_LOCAL_PORT",
    "MODEL_RELAY_SSH_USER"
)

foreach ($var in $envVars) {
    $value = [Environment]::GetEnvironmentVariable($var)
    if ($value) {
        Write-Host "$($var.PadRight(30)): $value"
    } else {
        Write-Host "$($var.PadRight(30)): [NOT SET]" -ForegroundColor DarkGray
    }
}
Write-Host ""

# -----------------------------------------------------------------------------
# Recomendações
# -----------------------------------------------------------------------------
Write-Host "[7/7] Recomendações" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor DarkGray

$recommendations = @()

if ($null -eq $tailscale) {
    $recommendations += "- Instalar Tailscale: https://tailscale.com/download"
}

if ($null -eq $ssh) {
    $recommendations += "- Instalar OpenSSH Client (se precisar de SSH tunnel)"
}

$serverHost = [Environment]::GetEnvironmentVariable("MODEL_RELAY_SERVER_HOST")
if (-not $serverHost) {
    $recommendations += "- Configurar: `$env:MODEL_RELAY_SERVER_HOST = '100.x.y.z'"
}

if ($recommendations.Count -eq 0) {
    Write-Host "✅ Ambiente parece pronto!" -ForegroundColor Green
    Write-Host "   Próximo passo:" -ForegroundColor Green
    Write-Host "   .\scripts\corp\connect-opencode.ps1 -ServerHost '100.x.y.z' -OpenBrowser"
} else {
    foreach ($rec in $recommendations) {
        Write-Host $rec -ForegroundColor Cyan
    }
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Check completo." -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
