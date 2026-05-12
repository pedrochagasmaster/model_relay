#Requires -Version 5.1
<#
.SYNOPSIS
    Anexa o CLI OpenCode ao servidor remoto via SSH tunnel

.DESCRIPTION
    Este script verifica se o tunnel SSH está ativo e executa 'opencode attach'
    para conectar o CLI local ao servidor OpenCode remoto.

.PARAMETER LocalPort
    Porta local do tunnel (padrão: 4096)

.PARAMETER ServerUrl
    URL do servidor OpenCode (padrão: http://127.0.0.1:4096)

.EXAMPLE
    .\attach-to-remote.ps1

.EXAMPLE
    .\attach-to-remote.ps1 -LocalPort 4097
#>

[CmdletBinding()]
param(
    [Parameter(HelpMessage = "Porta local do tunnel")]
    [int]$LocalPort = 4096,

    [Parameter(HelpMessage = "URL do servidor OpenCode")]
    [string]$ServerUrl = "http://127.0.0.1:4096"
)

$ErrorActionPreference = "Stop"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "model_relay :: Attach to Remote Server" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Verificar se opencode está instalado
$opencode = Get-Command opencode -ErrorAction SilentlyContinue
if ($null -eq $opencode) {
    Write-Host "❌ ERROR: OpenCode CLI não encontrado." -ForegroundColor Red
    Write-Host ""
    Write-Host "Instale o OpenCode primeiro:" -ForegroundColor Yellow
    Write-Host "  npm install -g opencode"
    exit 1
}

Write-Host "✅ OpenCode CLI encontrado" -ForegroundColor Green

# Verificar se o tunnel está ativo
Write-Host ""
Write-Host "🔍 Verificando tunnel SSH..." -ForegroundColor Cyan
Write-Host "   Testando porta local $LocalPort..." -ForegroundColor DarkGray

$testResult = Test-NetConnection -ComputerName "127.0.0.1" -Port $LocalPort -WarningAction SilentlyContinue

if (-not $testResult.TcpTestSucceeded) {
    Write-Host ""
    Write-Host "❌ Tunnel não está ativo na porta $LocalPort" -ForegroundColor Red
    Write-Host ""
    Write-Host "Inicie o tunnel primeiro:" -ForegroundColor Yellow
    Write-Host "  .\connect-via-ssh-local.ps1 -ServerIp '192.168.15.17' -SshUser 'pedro'" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Ou manualmente:" -ForegroundColor Yellow
    Write-Host "  ssh -N -L ${LocalPort}:127.0.0.1:4096 pedro@192.168.15.17" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Mantenha o terminal do tunnel ABERTO e execute este script em outra janela." -ForegroundColor Cyan
    exit 1
}

Write-Host "✅ Tunnel ativo na porta $LocalPort" -ForegroundColor Green

# Testar se o servidor retorna JSON (não HTML)
Write-Host ""
Write-Host "🧪 Verificando servidor..." -ForegroundColor Cyan

try {
    $response = Invoke-WebRequest -Uri "$ServerUrl/config/providers" -UseBasicParsing -TimeoutSec 5
    $content = $response.Content

    if ($content -match '^\s*[\{\[]') {
        Write-Host "✅ Servidor retornando JSON (modo 'serve' correto)" -ForegroundColor Green
    } else {
        Write-Host "⚠️  Servidor retornando HTML - pode estar em modo 'web' incorreto" -ForegroundColor Yellow
        Write-Host "   No servidor, use: opencode serve (não 'web')" -ForegroundColor Yellow
    }
} catch {
    Write-Host "⚠️  Não foi possível verificar o servidor: $_" -ForegroundColor Yellow
}

# Anexar ao servidor
Write-Host ""
Write-Host "🚀 Anexando ao servidor..." -ForegroundColor Green
Write-Host "   URL: $ServerUrl" -ForegroundColor White
Write-Host ""
Write-Host "Pressione Ctrl+C para desconectar quando terminar." -ForegroundColor Cyan
Write-Host ""

& opencode attach $ServerUrl

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Sessão encerrada." -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
