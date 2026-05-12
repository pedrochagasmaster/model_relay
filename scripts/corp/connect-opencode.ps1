#Requires -Version 5.1
<#
.SYNOPSIS
    Conecta ao servidor OpenCode do notebook corporativo

.DESCRIPTION
    Script para conectar ao servidor OpenCode rodando no notebook pessoal.
    Suporta acesso direto via Tailnet ou SSH tunnel.

.PARAMETER ServerHost
    IP ou hostname Tailnet do servidor (obrigatório)

.PARAMETER ServerPort
    Porta do servidor OpenCode (padrão: 4096)

.PARAMETER LocalPort
    Porta local para SSH tunnel (padrão: 4096)

.PARAMETER SshUser
    Usuário SSH no servidor (obrigatório apenas para SSH tunnel)

.PARAMETER UseSshTunnel
    Usar SSH tunnel em vez de acesso direto

.PARAMETER OpenBrowser
    Abrir navegador automaticamente após conectar

.EXAMPLE
    .\connect-opencode.ps1 -ServerHost "100.73.193.45" -OpenBrowser

.EXAMPLE
    .\connect-opencode.ps1 -ServerHost "100.73.193.45" -UseSshTunnel -SshUser "pedro" -OpenBrowser

.EXAMPLE
    # Com variáveis de ambiente
    $env:MODEL_RELAY_SERVER_HOST = "100.73.193.45"
    .\connect-opencode.ps1
#>

[CmdletBinding()]
param(
    [Parameter(HelpMessage = "IP ou hostname Tailnet do servidor")]
    [string]$ServerHost = $env:MODEL_RELAY_SERVER_HOST,

    [Parameter(HelpMessage = "Porta do servidor OpenCode")]
    [int]$ServerPort = 4096,

    [Parameter(HelpMessage = "Porta local para SSH tunnel")]
    [int]$LocalPort = 4096,

    [Parameter(HelpMessage = "Usuário SSH no servidor")]
    [string]$SshUser = $env:MODEL_RELAY_SSH_USER,

    [Parameter(HelpMessage = "Usar SSH tunnel em vez de acesso direto")]
    [switch]$UseSshTunnel,

    [Parameter(HelpMessage = "Abrir navegador automaticamente")]
    [switch]$OpenBrowser
)

$ErrorActionPreference = "Stop"

# -----------------------------------------------------------------------------
# Validações
# -----------------------------------------------------------------------------

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "model_relay :: Connect to OpenCode" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Validar ServerHost
if ([string]::IsNullOrWhiteSpace($ServerHost)) {
    Write-Host "❌ ERROR: ServerHost é obrigatório." -ForegroundColor Red
    Write-Host ""
    Write-Host "Defina via parâmetro:"
    Write-Host "  -ServerHost '100.x.y.z'" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Ou via variável de ambiente:"
    Write-Host "  `$env:MODEL_RELAY_SERVER_HOST = '100.x.y.z'" -ForegroundColor Yellow
    exit 1
}

# Auto-detectar portas de variáveis de ambiente
$envServerPort = [Environment]::GetEnvironmentVariable("MODEL_RELAY_SERVER_PORT")
if ($envServerPort -and $ServerPort -eq 4096) {
    $ServerPort = [int]$envServerPort
}

$envLocalPort = [Environment]::GetEnvironmentVariable("MODEL_RELAY_LOCAL_PORT")
if ($envLocalPort -and $LocalPort -eq 4096) {
    $LocalPort = [int]$envLocalPort
}

Write-Host "Configuração:" -ForegroundColor Yellow
Write-Host "  Server:     $ServerHost`:$ServerPort"
Write-Host "  Método:     $(if ($UseSshTunnel) { 'SSH Tunnel' } else { 'Tailnet Direto' })"

if ($UseSshTunnel) {
    Write-Host "  SSH User:   $(if ($SshUser) { $SshUser } else { '[PENDENTE]' })"
    Write-Host "  Local Port: $LocalPort"
}
Write-Host ""

# -----------------------------------------------------------------------------
# Modo: SSH Tunnel
# -----------------------------------------------------------------------------

if ($UseSshTunnel) {
    # Validar SshUser
    if ([string]::IsNullOrWhiteSpace($SshUser)) {
        Write-Host "❌ ERROR: SshUser é obrigatório para SSH tunnel." -ForegroundColor Red
        Write-Host ""
        Write-Host "Defina via parâmetro:"
        Write-Host "  -SshUser 'nome-do-usuario'" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "Ou via variável de ambiente:"
        Write-Host "  `$env:MODEL_RELAY_SSH_USER = 'nome-do-usuario'" -ForegroundColor Yellow
        exit 1
    }

    # Verificar SSH disponível
    $ssh = Get-Command ssh -ErrorAction SilentlyContinue
    if ($null -eq $ssh) {
        Write-Host "❌ ERROR: SSH client não encontrado." -ForegroundColor Red
        Write-Host ""
        Write-Host "Instale OpenSSH Client:" -ForegroundColor Yellow
        Write-Host "  Configurações > Aplicativos > Recursos opcionais > OpenSSH Client"
        exit 1
    }

    Write-Host "🔌 Iniciando SSH tunnel..." -ForegroundColor Cyan
    Write-Host "   Local:    http://127.0.0.1:$LocalPort"
    Write-Host "   Remote:   ${ServerHost}:$ServerPort"
    Write-Host "   Via:      $SshUser@$ServerHost"
    Write-Host ""
    Write-Host "⚠️  Mantenha esta janela do PowerShell aberta!" -ForegroundColor Yellow
    Write-Host "   Pressione Ctrl+C para encerrar o tunnel."
    Write-Host ""

    # Construir argumentos SSH
    $sshArgs = @(
        "-N"                                # Não executar comando remoto
        "-L", "${LocalPort}:127.0.0.1:${ServerPort}"  # Port forwarding
        "${SshUser}@${ServerHost}"
    )

    # Iniciar SSH em background
    try {
        $sshProcess = Start-Process -FilePath "ssh" `
            -ArgumentList $sshArgs `
            -WindowStyle Hidden `
            -PassThru

        Write-Host "⏳ Aguardando tunnel estabilizar..." -ForegroundColor DarkGray
        Start-Sleep -Seconds 3

        # Testar conexão local
        Write-Host "🧪 Testando conexão local..." -ForegroundColor DarkGray
        $testResult = Test-NetConnection -ComputerName "127.0.0.1" -Port $LocalPort -WarningAction SilentlyContinue

        if (-not $testResult.TcpTestSucceeded) {
            Write-Host "❌ Falha no tunnel. Verifique:" -ForegroundColor Red
            Write-Host "   - Servidor SSH está rodando no $ServerHost"
            Write-Host "   - Credenciais SSH estão configuradas"
            Write-Host "   - Firewall permite SSH"
            Stop-Process -Id $sshProcess.Id -Force -ErrorAction SilentlyContinue
            exit 1
        }

        $localUrl = "http://127.0.0.1:$LocalPort"
        Write-Host "✅ Tunnel ativo!" -ForegroundColor Green
        Write-Host ""
        Write-Host "🌐 Acesse: $localUrl" -ForegroundColor Cyan

        if ($OpenBrowser) {
            Write-Host "🚀 Abrindo navegador..." -ForegroundColor Green
            Start-Process $localUrl
        }

        Write-Host ""
        Write-Host "Pressione Ctrl+C para encerrar..." -ForegroundColor Yellow

        # Aguardar processo
        try {
            $sshProcess.WaitForExit()
        } catch {
            # Ctrl+C pressionado
        } finally {
            if (-not $sshProcess.HasExited) {
                Stop-Process -Id $sshProcess.Id -Force -ErrorAction SilentlyContinue
            }
            Write-Host ""
            Write-Host "🛑 Tunnel encerrado." -ForegroundColor Yellow
        }

    } catch {
        Write-Host "❌ Erro ao iniciar SSH: $_" -ForegroundColor Red
        exit 1
    }

# -----------------------------------------------------------------------------
# Modo: Acesso Direto
# -----------------------------------------------------------------------------

} else {
    Write-Host "🌐 Testando conexão direta via Tailnet..." -ForegroundColor Cyan
    Write-Host "   Target: http://$ServerHost`:$ServerPort"
    Write-Host ""

    # Testar conectividade
    try {
        $testResult = Test-NetConnection -ComputerName $ServerHost -Port $ServerPort -WarningAction SilentlyContinue

        if (-not $testResult.TcpTestSucceeded) {
            Write-Host "❌ Conexão falhou." -ForegroundColor Red
            Write-Host ""
            Write-Host "Verifique:" -ForegroundColor Yellow
            Write-Host "  ✓ Tailscale conectado neste notebook corporativo"
            Write-Host "  ✓ Tailscale conectado no servidor"
            Write-Host "  ✓ Servidor OpenCode está rodando"
            Write-Host "  ✓ Firewall permite conexões da Tailnet"
            Write-Host ""
            Write-Host "Tente SSH tunnel se Tailscale estiver bloqueado:" -ForegroundColor Cyan
            Write-Host "  -UseSshTunnel -SshUser 'nome-do-usuario'" -ForegroundColor Yellow
            exit 1
        }

        Write-Host "✅ Conexão bem-sucedida!" -ForegroundColor Green

        $url = "http://$ServerHost`:$ServerPort"
        Write-Host ""
        Write-Host "🌐 Acesse: $url" -ForegroundColor Cyan

        if ($OpenBrowser) {
            Write-Host "🚀 Abrindo navegador..." -ForegroundColor Green
            Start-Process $url
        }

    } catch {
        Write-Host "❌ Erro ao testar conexão: $_" -ForegroundColor Red
        exit 1
    }
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
