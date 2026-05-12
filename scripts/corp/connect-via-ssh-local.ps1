#Requires -Version 5.1
<#
.SYNOPSIS
    Conecta ao OpenCode via SSH tunnel (rede local)
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, HelpMessage = "IP local do servidor na rede WiFi/Ethernet")]
    [string]$ServerIp,

    [Parameter(HelpMessage = "Usuario SSH no servidor")]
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
    Write-Host "ERROR: IP invalido: $ServerIp" -ForegroundColor Red
    exit 1
}

Write-Host "Configuracao:" -ForegroundColor Yellow
Write-Host "  Servidor:   ${ServerIp}:${ServerPort}"
Write-Host "  SSH User:   $SshUser"
Write-Host "  Local:      http://127.0.0.1:$LocalPort"
Write-Host ""

# Verificar SSH
$ssh = Get-Command ssh -ErrorAction SilentlyContinue
if ($null -eq $ssh) {
    Write-Host "ERROR: OpenSSH Client nao encontrado." -ForegroundColor Red
    Write-Host ""
    Write-Host "Instale: Configuracoes > Aplicativos > Recursos opcionais > OpenSSH Client"
    exit 1
}

Write-Host "SSH client encontrado" -ForegroundColor Green

# Testar conectividade SSH
Write-Host ""
Write-Host "Testando conectividade SSH..." -ForegroundColor Cyan
Write-Host "   ${ServerIp}:22" -ForegroundColor DarkGray

$testResult = Test-NetConnection -ComputerName $ServerIp -Port 22 -WarningAction SilentlyContinue

if (-not $testResult.TcpTestSucceeded) {
    Write-Host "Nao foi possivel conectar ao SSH na porta 22." -ForegroundColor Red
    Write-Host ""
    Write-Host "Verifique:" -ForegroundColor Yellow
    Write-Host "  - Ambos notebooks estao na MESMA rede"
    Write-Host "  - Servidor esta ligado e conectado"
    Write-Host "  - IP $ServerIp esta correto"
    Write-Host "  - Firewall do servidor permite SSH"
    exit 1
}

Write-Host "SSH acessivel na rede local" -ForegroundColor Green

# Iniciar tunnel
Write-Host ""
Write-Host "Iniciando SSH tunnel..." -ForegroundColor Cyan
Write-Host "   Local:    http://127.0.0.1:$LocalPort" -ForegroundColor White
Write-Host "   Remoto:   127.0.0.1:$ServerPort (no servidor)" -ForegroundColor DarkGray
Write-Host "   Via:      $SshUser@${ServerIp}:22" -ForegroundColor DarkGray
Write-Host ""
Write-Host "MANTENHA ESTA JANELA ABERTA!" -ForegroundColor Yellow -BackgroundColor Black
Write-Host "   Pressione Ctrl+C para encerrar." -ForegroundColor Yellow
Write-Host ""

# Verificar se porta local esta livre
$localTest = Test-NetConnection -ComputerName "127.0.0.1" -Port $LocalPort -WarningAction SilentlyContinue
if ($localTest.TcpTestSucceeded) {
    Write-Host "Porta local $LocalPort ja esta em uso." -ForegroundColor Yellow
    $LocalPort = 4097
    Write-Host "   Tentando porta $LocalPort..." -ForegroundColor Yellow
}

$localUrl = "http://127.0.0.1:$LocalPort"

# Construir comando SSH
$sshArgs = @(
    "-N",
    "-L", "${LocalPort}:127.0.0.1:${ServerPort}",
    "-o", "ServerAliveInterval=60",
    "-o", "ServerAliveCountMax=3",
    "${SshUser}@${ServerIp}"
)

# Iniciar SSH
Write-Host "Conectando..." -ForegroundColor Green
Write-Host ""

try {
    if ($OpenBrowser) {
        $sshProcess = Start-Process -FilePath "ssh" -ArgumentList $sshArgs -WindowStyle Hidden -PassThru
        Write-Host "Aguardando tunnel estabilizar..." -ForegroundColor DarkGray
        Start-Sleep -Seconds 3

        $tunnelTest = Test-NetConnection -ComputerName "127.0.0.1" -Port $LocalPort -WarningAction SilentlyContinue
        if ($tunnelTest.TcpTestSucceeded) {
            Write-Host "Tunnel ativo!" -ForegroundColor Green
            Write-Host "Abrindo: $localUrl" -ForegroundColor Cyan
            Start-Process $localUrl
        } else {
            Write-Host "Tunnel pode ter falhado. Verifique a senha SSH." -ForegroundColor Yellow
        }

        Write-Host ""
        Write-Host "Pressione Ctrl+C para encerrar..." -ForegroundColor Yellow
        Wait-Process -Id $sshProcess.Id
    } else {
        Write-Host "Digite a senha SSH quando solicitado..." -ForegroundColor Cyan
        Write-Host ""
        & ssh @sshArgs
    }
} catch {
    Write-Host ""
    Write-Host "Tunnel encerrado." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
