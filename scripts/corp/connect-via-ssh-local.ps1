#Requires -Version 5.1
<#
.SYNOPSIS
    Conecta ao OpenCode via SSH tunnel (rede local)

.DESCRIPTION
    Script para Windows corporativo conectar ao OpenCode no notebook pessoal
    via SSH tunnel pela mesma rede WiFi/Ethernet local.
    NÃO requer Tailscale no corporativo.

.PARAMETER ServerIp
    IP local do servidor (ex: 192.168.15.17)

.PARAMETER SshUser
    Usuário SSH no servidor (padrão: pedro)

.PARAMETER LocalPort
    Porta local no corporativo (padrão: 4096)

.PARAMETER ServerPort
    Porta do OpenCode no servidor (padrão: 4096)

.PARAMETER OpenBrowser
    Abrir navegador automaticamente

.EXAMPLE
    .\connect-via-ssh-local.ps1 -ServerIp "192.168.15.17"

.EXAMPLE
    .\connect-via-ssh-local.ps1 -ServerIp "192.168.15.17" -SshUser "pedro" -OpenBrowser
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, HelpMessage = "IP local do servidor na rede WiFi/Ethernet")]
    [string]$ServerIp,

    [Parameter(HelpMessage = "Usuário SSH no servidor")]
    [string]$SshUser = "pedro",

    [Parameter(HelpMessage = "Porta local no corporativo")]
    [int]$LocalPort = 4096,

    [Parameter(HelpMessage = "Porta do OpenCode no servidor")]
    [int]$ServerPort = 4096,

    [Parameter(HelpMessage = "Abrir navegador automaticamente")]
    [switch]$OpenBrowser
)

$ErrorActionPreference = "Stop"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "model_relay :: SSH Local Tunnel" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# Validar IP
if ($ServerIp -notmatch '^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$') {
    Write-Host "❌ ERROR: IP inválido: $ServerIp" -ForegroundColor Red
    exit 1
}

Write-Host "Configuração:" -ForegroundColor Yellow
Write-Host "  Servidor:   $ServerIp`:$ServerPort"
Write-Host "  SSH User:   $SshUser"
Write-Host "  Local:      http://127.0.0.1:$LocalPort"
Write-Host ""

# Verificar SSH
$ssh = Get-Command ssh -ErrorAction SilentlyContinue
if ($null -eq $ssh) {
    Write-Host "❌ ERROR: OpenSSH Client não encontrado." -ForegroundColor Red
    Write-Host ""
    Write-Host "Instale:" -ForegroundColor Yellow
    Write-Host "  Configurações > Aplicativos > Recursos opcionais > OpenSSH Client"
    exit 1
}

Write-Host "✅ SSH client encontrado" -ForegroundColor Green

# Testar conectividade SSH
Write-Host ""
Write-Host "🧪 Testando conectividade SSH..." -ForegroundColor Cyan
Write-Host "   $ServerIp`:22" -ForegroundColor DarkGray

$testResult = Test-NetConnection -ComputerName $ServerIp -Port 22 -WarningAction SilentlyContinue

if (-not $testResult.TcpTestSucceeded) {
    Write-Host "❌ Não foi possível conectar ao SSH na porta 22." -ForegroundColor Red
    Write-Host ""
    Write-Host "Verifique:" -ForegroundColor Yellow
    Write-Host "  ✓ Ambos notebooks estão na MESMA rede WiFi/Ethernet"
    Write-Host "  ✓ Servidor está ligado e conectado à rede"
    Write-Host "  ✓ IP $ServerIp está correto"
    Write-Host "  ✓ Firewall do servidor permite SSH (porta 22)"
    Write-Host ""
    Write-Host "Para verificar o IP do servidor:" -ForegroundColor Cyan
    Write-Host "  No servidor Linux: ip addr | grep 'inet '"
    exit 1
}

Write-Host "✅ SSH acessível na rede local" -ForegroundColor Green

# Iniciar tunnel
Write-Host ""
Write-Host "🔌 Iniciando SSH tunnel..." -ForegroundColor Cyan
Write-Host "   Local:    http://127.0.0.1:$LocalPort" -ForegroundColor White
Write-Host "   Remoto:   127.0.0.1:$ServerPort (no servidor)" -ForegroundColor DarkGray
Write-Host "   Via:      $SshUser@${ServerIp}:22" -ForegroundColor DarkGray
Write-Host ""
Write-Host "⚠️  MANTENHA ESTA JANELA ABERTA!" -ForegroundColor Yellow -BackgroundColor Black
Write-Host "   Pressione Ctrl+C para encerrar." -ForegroundColor Yellow
Write-Host ""

# Verificar se porta local está livre
$localTest = Test-NetConnection -ComputerName "127.0.0.1" -Port $LocalPort -WarningAction SilentlyContinue
if ($localTest.TcpTestSucceeded) {
    Write-Host "⚠️  Porta local $LocalPort já está em uso." -ForegroundColor Yellow
    $LocalPort = 4097
    Write-Host "   Tentando porta $LocalPort..." -ForegroundColor Yellow
}

$localUrl = "http://127.0.0.1:$LocalPort"

# Construir comando SSH
$sshArgs = @(
    "-N"                                           # Não executar comando remoto
    "-L", "${LocalPort}:127.0.0.1:${ServerPort}"   # Port forwarding
    "-o", "ServerAliveInterval=60"                 # Keep alive
    "-o", "ServerAliveCountMax=3"                  # Keep alive
    "${SshUser}@${ServerIp}"
)

# Iniciar SSH
Write-Host "🚀 Conectando..." -ForegroundColor Green
Write-Host "   ssh $($sshArgs -join ' ')" -ForegroundColor DarkGray
Write-Host ""

try {
    if ($OpenBrowser) {
        # Iniciar SSH em background e abrir browser
        $sshProcess = Start-Process -FilePath "ssh" -ArgumentList $sshArgs -WindowStyle Hidden -PassThru

        Write-Host "⏳ Aguardando tunnel estabilizar..." -ForegroundColor DarkGray
        Start-Sleep -Seconds 3

        # Testar conexão
        $tunnelTest = Test-NetConnection -ComputerName "127.0.0.1" -Port $LocalPort -WarningAction SilentlyContinue
        if ($tunnelTest.TcpTestSucceeded) {
            Write-Host "✅ Tunnel ativo!" -ForegroundColor Green
            Write-Host "🌐 Abrindo: $localUrl" -ForegroundColor Cyan
            Start-Process $localUrl
        } else {
            Write-Host "⚠️  Tunnel pode ter falhado. Verifique a senha SSH." -ForegroundColor Yellow
        }

        Write-Host ""
        Write-Host "Pressione Ctrl+C para encerrar..." -ForegroundColor Yellow
        Wait-Process -Id $sshProcess.Id
    } else {
        # SSH em foreground (para ver prompts de senha/chave)
        Write-Host "📝 Digite a senha SSH quando solicitado..." -ForegroundColor Cyan
        Write-Host ""
        & ssh @sshArgs
    }
} catch {
    Write-Host ""
    Write-Host "🛑 Tunnel encerrado." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
