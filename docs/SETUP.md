# SETUP.md - Guia Completo de Instalação

## Pré-requisitos

### Notebook Servidor (pessoal)

- [ ] Linux, macOS ou WSL2 no Windows
- [ ] Tailscale instalado e logado
- [ ] OpenCode instalado (`npm install -g opencode` ou via package manager)
- [ ] Acesso à internet para download de modelos (no primeiro uso)

### Notebook Corporativo (cliente)

- [ ] Windows 10/11 com PowerShell 5.1+ (ou PowerShell 7+)
- [ ] Tailscale instalado (preferencial)
- [ ] SSH client (se usar SSH tunnel)
- [ ] Acesso ao mesmo Tailnet do servidor

---

## Passo a Passo - Notebook Servidor

### 1. Instalar Tailscale

```bash
# Ubuntu/Debian
curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/noble.noarmor.gpg | sudo tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/noble.tailscale-keyring.list | sudo tee /etc/apt/sources.list.d/tailscale.list
sudo apt update
sudo apt install tailscale

# macOS
brew install tailscale

# Iniciar
sudo tailscale up
```

Verifique:
```bash
tailscale status
tailscale ip -4
```

### 2. Instalar OpenCode

```bash
# Via npm (requer Node.js 18+)
npm install -g opencode

# Ou via Homebrew (macOS/Linux)
brew install opencode

# Verificar
opencode --version
```

### 3. Autenticar Providers

```bash
# Listar providers disponíveis
opencode auth list

# Login no OpenCode Go (recomendado)
opencode auth login

# Ou configure via variáveis de ambiente
export OPENAI_API_KEY="sk-..."
export GROQ_API_KEY="gsk_..."
```

### 4. Clonar e Configurar model_relay

```bash
git clone https://github.com/pedro-chagas/model_relay.git
cd model_relay

# Verifique seu ambiente
./scripts/server/check-server-env.sh

# Copie e edite o .env
cp .env.example .env
nano .env  # ou seu editor preferido
```

Preencha no `.env`:
```bash
OPENCODE_HOST="$(tailscale ip -4 | head -1)"
OPENCODE_PORT=4096
OPENCODE_SERVER_MODE=serve
```

### 5. Iniciar o Servidor

```bash
# Carregue as variáveis
source .env

# Inicie
./scripts/server/start-opencode-server.sh
```

Você deve ver:
```
Host: 100.x.y.z
Port: 4096
URL: http://100.x.y.z:4096
Starting opencode API server...
```

---

## Passo a Passo - Notebook Corporativo

### 1. Instalar Tailscale (se permitido)

```powershell
# Baixe em https://pkgs.tailscale.com/stable/#windows
# Ou via winget (se disponível)
winget install tailscale
```

Conecte à mesma tailnet do servidor.

### 2. Instalar OpenSSH (se usar SSH tunnel)

```powershell
# Windows 10/11 já inclui OpenSSH client
# Verifique:
ssh -V

# Se não estiver disponível:
# Settings > Apps > Optional features > OpenSSH Client
```

### 3. Clonar e Configurar model_relay

```powershell
git clone https://github.com/pedro-chagas/model_relay.git
cd model_relay

# Verifique seu ambiente
.\scripts\corp\check-corp-env.ps1

# Configure variáveis de ambiente
$env:MODEL_RELAY_SERVER_HOST = "100.73.193.45"
$env:MODEL_RELAY_SERVER_PORT = "4096"
```

### 4. Testar Conexão

**Opção A: Acesso Direto (recomendado)**

```powershell
.\scripts\corp\connect-opencode.ps1 -ServerHost "100.73.193.45" -OpenBrowser
```

**Opção B: SSH Tunnel (se necessário)**

```powershell
.\scripts\corp\connect-opencode.ps1 `
  -ServerHost "100.73.193.45" `
  -UseSshTunnel `
  -SshUser "pedro" `
  -OpenBrowser
```

---

## Configuração Avançada

### Usar MagicDNS em vez de IP

Se preferir usar hostname em vez de IP numérico:

```bash
# No servidor, descubra seu hostname
tailscale status --json | grep DNSName
# "DNSName": "seu-host.tailxyz.ts.net."
```

Edite `.env`:
```bash
OPENCODE_HOST="seu-host.tailxyz.ts.net"
```

### Múltiplos Servidores

Você pode rodar múltiplas instâncias em portas diferentes:

```bash
# Terminal 1 - servidor principal
export OPENCODE_PORT=4096
./scripts/server/start-opencode-server.sh

# Terminal 2 - servidor secundário
export OPENCODE_PORT=4097
./scripts/server/start-opencode-server.sh
```

### Auto-start com Systemd

Crie um serviço systemd para iniciar automaticamente:

```bash
sudo tee /etc/systemd/system/opencode-relay.service > /dev/null <<EOF
[Unit]
Description=OpenCode Relay Server
After=network-online.target tailscaled.service
Wants=network-online.target

[Service]
Type=simple
User=pedro
Environment="OPENCODE_HOST=100.73.193.45"
Environment="OPENCODE_PORT=4096"
Environment="HOME=/home/pedro"
WorkingDirectory=/home/pedro/model_relay
ExecStart=/home/pedro/model_relay/scripts/server/start-opencode-server.sh
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable opencode-relay
sudo systemctl start opencode-relay
```

---

## Verificação Final

No servidor:
```bash
sudo ss -ltnp | grep opencode
# Deve mostrar: 100.x.y.z:4096
```

No corporativo:
```powershell
Test-NetConnection -ComputerName 100.73.193.45 -Port 4096
# Deve retornar: TcpTestSucceeded : True
```

Para uso com `opencode-remote`, valide a API:

```powershell
Invoke-RestMethod -Uri "http://100.73.193.45:4096/global/health"
```

---

## Próximos Passos

- Configure [Tailscale ACLs](docs/SECURITY.md#tailscale-acls) para restringir acesso
- Adicione autenticação com [nginx + basic auth](docs/SECURITY.md#nginx-basic-auth) se necessário
- Leia [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) se encontrar problemas
