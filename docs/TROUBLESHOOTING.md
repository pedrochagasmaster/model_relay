# TROUBLESHOOTING.md - Resolução de Problemas

## Índice

1. [Tailscale não conecta](#tailscale-não-conecta)
2. [IP Tailnet não aparece](#ip-tailnet-não-aparece)
3. [Browser não abre](#browser-não-abre)
4. [Porta ocupada](#porta-ocupada)
5. ["opencode" não encontrado](#opencode-não-encontrado)
6. [OPENCODE_SERVER_PASSWORD ausente](#opencode_server_password-ausente)
7. [Firewall local bloqueando](#firewall-local-bloqueando)
8. [Corporate notebook bloqueando Tailscale](#corporate-notebook-bloqueando-tailscale)
9. [Alternativa com SSH tunnel](#alternativa-com-ssh-tunnel)
10. [Diferença entre servidor rodando e autenticação](#diferença-entre-servidor-rodando-e-autenticação)
11. [Erro JSON Parse: Unrecognized token '<'](#erro-json-parse-unrecognized-token-)

---

## Tailscale não conecta

### Sintomas
```bash
tailscale status
# "Logged out" ou "Stopped"
```

### Solução
```bash
# Iniciar tailscale
sudo tailscale up

# Se precisar de login via browser
sudo tailscale up --operator=$USER

# Verificar status detalhado
tailscale status --json | jq '.Self.Online'
```

### Causas comuns
- Tailscale service não iniciado: `sudo systemctl start tailscaled`
- Autenticação expirada: faça login novamente
- Conflito de rede: verifique se não há outra VPN ativa

---

## IP Tailnet não aparece

### Sintomas
```bash
tailscale ip -4
# (sem saída)
```

### Solução
```bash
# Verificar se está logado
tailscale status

# Se não estiver logado
sudo tailscale up

# Verificar IP completo
tailscale status --json | jq -r '.TailscaleIPs[0]'
```

### Causas comuns
- Tailscale não foi iniciado após boot
- Usuário não tem permissões
- Tailscale em estado "NeedsLogin"

---

## Browser não abre

### Sintomas
- Script executa mas browser não inicia
- URL não abre automaticamente

### Solução Linux/macOS
```bash
# Abrir manualmente
xdg-open http://100.73.193.45:4096  # Linux
open http://100.73.193.45:4096       # macOS
```

### Solução Windows
```powershell
Start-Process "http://100.73.193.45:4096"
```

### Verificação
```bash
# Teste se porta responde
curl -v http://100.73.193.45:4096

# Deve retornar HTTP 200 ou redirect
```

---

## Porta ocupada

### Sintomas
```
ERROR: Port 4096 is already in use
```

### Diagnóstico
```bash
# Descobrir quem usa a porta
sudo lsof -i :4096
# ou
sudo ss -ltnp | grep 4096

# Resultado exemplo:
# opencode  1234  pedro  ...  LISTEN
```

### Solução
```bash
# Opção 1: Usar outra porta
export OPENCODE_PORT=4097
./scripts/server/start-opencode-server.sh

# Opção 2: Matar processo ocupante
kill -15 <PID>  # graceful
# ou
kill -9 <PID>   # force
```

### Portas alternativas comuns
- 4096 (padrão)
- 4097, 4098, 4099
- 8080, 8081, 8082
- 3000, 3001

---

## "opencode" não encontrado

### Sintomas
```bash
opencode --version
# "command not found"
```

### Solução

**Via npm:**
```bash
npm install -g opencode
```

**Via Homebrew:**
```bash
brew install opencode
```

**Verificar PATH:**
```bash
# Onde está instalado?
which opencode
ls -la $(npm root -g)/opencode  # se via npm
echo $PATH | tr ':' '\n' | grep node
```

**Adicionar ao PATH (se necessário):**
```bash
# Adicionar ao ~/.zshrc ou ~/.bashrc
export PATH="$HOME/.nvm/versions/node/v22/bin:$PATH"
```

---

## OPENCODE_SERVER_PASSWORD ausente

### Sintomas
```
ERROR: OPENCODE_SERVER_PASSWORD is not set
```

### IMPORTANTE
`OPENCODE_SERVER_PASSWORD` habilita HTTP basic auth. Se essa variável não estiver definida, o servidor sobe sem senha.

### Solução

A segurança é garantida por:
1. **Tailnet privada** - apenas dispositivos autorizados
2. **Bind no IP Tailnet** - não exposto publicamente
3. **Tailscale ACLs** - controle de acesso granular

Se precisar de autenticação adicional, use:
- **SSH tunnel** (autenticado via SSH)
- **Nginx + basic auth** (ver [SECURITY.md](SECURITY.md))

Para prosseguir sem senha (aceitando os riscos):
```bash
# Defina qualquer valor para suprimir o erro
export OPENCODE_SERVER_PASSWORD="tailnet-only-security"
./scripts/server/start-opencode-server.sh
```

---

## Firewall local bloqueando

### Sintomas
```bash
curl http://100.73.193.45:4096/global/health
# "Connection refused" ou timeout
```

Mas:
```bash
sudo ss -ltnp | grep opencode
# Mostra processo ouvindo na porta
```

### Diagnóstico Linux
```bash
# Verificar UFW
sudo ufw status

# Verificar iptables
sudo iptables -L -n | grep 4096

# Verificar firewalld (Fedora/RHEL)
sudo firewall-cmd --list-ports
```

### Solução Linux

**UFW:**
```bash
sudo ufw allow from 100.64.0.0/10 to any port 4096 comment "Tailnet OpenCode"
```

**iptables:**
```bash
sudo iptables -A INPUT -p tcp -s 100.64.0.0/10 --dport 4096 -j ACCEPT
```

**firewalld:**
```bash
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="100.64.0.0/10" port port="4096" protocol="tcp" accept'
sudo firewall-cmd --reload
```

### Nota
Tailscale tipicamente gerencia seu próprio firewall. Se estiver bloqueando, verifique:
```bash
sudo iptables -L -n | grep tailscale
```

---

## Corporate notebook bloqueando Tailscale

### Sintomas
- Tailscale instalado mas não conecta
- "DERP connection failed"
- Timeouts em `tailscale status`

### Diagnóstico
```powershell
# Windows - testar conectividade DERP
tailscale netcheck

# Verificar se UDP 41641 está bloqueado
tailscale status --json | jq '.DERPMap'
```

### Solução 1: Forçar DERP (TCP 443)

Tailscale automaticamente fallback para DERP se UDP falhar:
```powershell
# Normalmente automático, mas pode forçar:
$env:TS_DEBUG_DERP="true"
tailscale up
```

### Solução 2: Usar SSH Tunnel (recomendado)

Se Tailscale UDP for completamente bloqueado:

```powershell
# No notebook corporativo
.\scripts\corp\connect-opencode.ps1 `
  -ServerHost "100.73.193.45" `
  -UseSshTunnel `
  -SshUser "pedro" `
  -OpenBrowser
```

O tráfego passa por SSH (porta 22) que tipicamente é permitida.

### Solução 3: Proxy corporativo

Configure proxy no Tailscale:
```powershell
# Windows
[Environment]::SetEnvironmentVariable("HTTP_PROXY", "http://proxy.corp:8080", "User")
tailscale up
```

---

## Alternativa com SSH tunnel

### Quando usar

- Tailscale bloqueado no corporativo
- Política de segurança prefere SSH
- Precisa de autenticação adicional

### Diagrama

```
┌─────────────────────┐      SSH (22)       ┌─────────────────────┐
│   Notebook          │  ◄─────────────────  │   Notebook          │
│   Corporativo       │    Tunnel cripto     │   Pessoal           │
│                     │                      │                     │
│  localhost:4096 ────┼──────────────────────┼──► 127.0.0.1:4096   │
│  (browser aqui)     │                      │  (opencode aqui)    │
└─────────────────────┘                      └─────────────────────┘
```

### Manual (Linux/macOS)

```bash
# No notebook corporativo
ssh -N -L 4096:127.0.0.1:4096 pedro@100.73.193.45

# Use o cliente remoto contra: http://127.0.0.1:4096
```

Flags:
- `-N`: Não executar comando remoto (só port forward)
- `-L`: Local port forwarding
- `4096:127.0.0.1:4096`: local_port:remote_host:remote_port

### Manual (Windows)

```powershell
ssh -N -L 4096:127.0.0.1:4096 pedro@100.73.193.45
```

Ou use o script PowerShell:
```powershell
.\scripts\corp\connect-opencode.ps1 -UseSshTunnel -SshUser "pedro"
```

### Segurança do SSH tunnel

- Autenticação via chave SSH ou senha
- Tráfego criptografado end-to-end
- Não exposto em nenhuma interface de rede
- Funciona mesmo com Tailscale bloqueado

---

## Diferença entre servidor rodando e autenticação

### Conceitos separados

| Componente | Função | Onde configura |
|------------|--------|----------------|
| **Servidor OpenCode** | Recebe requisições HTTP | `opencode serve` |
| **Autenticação de providers** | Acessar APIs de modelos | `opencode auth` |

### Verificar servidor

```bash
# Servidor está rodando?
curl http://100.73.193.45:4096/global/health

# Deve retornar JSON com healthy=true
```

### Verificar autenticação

```bash
# Quais providers estão autenticados?
opencode auth list

# Resultado esperado:
# ● OpenCode Go [api]
# ● OpenAI [OPENAI_API_KEY]
# ● Groq [GROQ_API_KEY]
```

### Erros comuns de confusão

**"Servidor inicia mas não consigo usar modelos"**
- Servidor está OK (bind correto)
- Problema: autenticação de provider
- Solução: `opencode auth login` ou definir env vars

**"Provider autenticado mas servidor não inicia"**
- Providers OK
- Problema: bind, porta, ou OPENCODE_HOST
- Solução: verificar `./scripts/server/check-server-env.sh`

### Teste completo

```bash
# 1. Verifique autenticação
opencode auth list

# 2. Inicie servidor
./scripts/server/start-opencode-server.sh

# 3. Teste conectividade
curl http://100.73.193.45:4096/global/health

# 4. Rode o cliente remoto e tente listar modelos
# Se falhar, verifique logs do servidor
```

---

## Logs e Debug

### OpenCode verbose

```bash
# Com logs detalhados
opencode serve --hostname 100.73.193.45 --port 4096

---

## Erro JSON Parse: Unrecognized token '<'

### Sintomas
```text
config.providers: SyntaxError: JSON Parse error: Unrecognized token '<'
provider.list: SyntaxError: JSON Parse error: Unrecognized token '<'
```

### Causa
O servidor remoto está em modo `opencode web`, então endpoints como `/api/config/providers` e `/api/models` retornam HTML da UI. O cliente remoto espera JSON e quebra ao encontrar `<!doctype html>`.

### Diagnóstico
```powershell
Invoke-WebRequest -Uri "http://127.0.0.1:4096/api/config/providers"
```

Se a resposta começar com `<!doctype html>`, o servidor está em `web`.

### Solução
```bash
export OPENCODE_SERVER_MODE=serve
./scripts/server/start-opencode-server.sh
```

Ou diretamente:
```bash
opencode serve --hostname 100.73.193.45 --port 4096
```

### Verificação
```powershell
Invoke-RestMethod -Uri "http://127.0.0.1:4096/global/health"
```

O esperado é um objeto JSON com `healthy: true`.
```

### Tailscale verbose

```bash
# Ver logs
sudo journalctl -u tailscaled -f

# Ou
sudo tailscale up --verbose
```

### Script de diagnóstico completo

```bash
#!/bin/bash
# run-all-checks.sh

echo "=== Model Relay Diagnostics ==="
echo ""
echo "[Server Environment]"
./scripts/server/check-server-env.sh

echo ""
echo "[Network Tests]"
echo "Testing localhost..."
curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:4096 || echo "Failed"

echo "Testing Tailnet IP..."
curl -s -o /dev/null -w "%{http_code}" http://$(tailscale ip -4 | head -1):4096 || echo "Failed"

echo ""
echo "[Tailscale Routes]"
ip route | grep tailscale || echo "No tailscale routes"

echo ""
echo "Done."
```

---

## Ainda com problemas?

1. Verifique [GitHub Issues](https://github.com/pedro-chagas/model_relay/issues)
2. Consulte [Tailscale Forums](https://forum.tailscale.com)
3. Veja [OpenCode Docs](https://docs.opencode.ai)
4. Execute todos os checks e colete logs antes de pedir ajuda
