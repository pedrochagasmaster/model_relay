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
10. [Erro JSON Parse: Unrecognized token '<'](#erro-json-parse-unrecognized-token-)
11. [Diferença entre servidor rodando e autenticação](#diferença-entre-servidor-rodando-e-autenticação)

---

## Tailscale não conecta

### Sintomas
```bash
tailscale status
# "Logged out" ou "Stopped"
```

### Solução
```bash
sudo tailscale up
sudo tailscale up --operator=$USER
tailscale status --json | jq '.Self.Online'
```

---

## IP Tailnet não aparece

### Sintomas
```bash
tailscale ip -4
```

### Solução
```bash
tailscale status
sudo tailscale up
tailscale status --json | jq -r '.TailscaleIPs[0]'
```

---

## Browser não abre

### Solução Windows
```powershell
Start-Process "http://100.73.193.45:4096"
```

---

## Porta ocupada

### Sintomas
```text
ERROR: Port 4096 is already in use
```

### Solução
```bash
export OPENCODE_PORT=4097
./scripts/server/start-opencode-server.sh
```

---

## "opencode" não encontrado

### Solução
```bash
npm install -g opencode
brew install opencode
```

---

## OPENCODE_SERVER_PASSWORD ausente

`OPENCODE_SERVER_PASSWORD` habilita HTTP basic auth. Se essa variável não estiver definida, o servidor sobe sem senha.

---

## Firewall local bloqueando

### Sintomas
```bash
curl http://100.73.193.45:4096/global/health
```

---

## Corporate notebook bloqueando Tailscale

### Solução
```powershell
.\scripts\corp\connect-opencode.ps1 `
  -ServerHost "100.73.193.45" `
  -UseSshTunnel `
  -SshUser "pedro" `
  -OpenBrowser
```

---

## Alternativa com SSH tunnel

```bash
ssh -N -L 4096:127.0.0.1:4096 pedro@100.73.193.45
```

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

---

## Diferença entre servidor rodando e autenticação

| Componente | Função | Onde configura |
|------------|--------|----------------|
| **Servidor OpenCode** | Recebe requisições HTTP | `opencode serve` |
| **Autenticação de providers** | Acessar APIs de modelos | `opencode auth` |

### Verificar servidor
```bash
curl http://100.73.193.45:4096/global/health
```

### Verificar autenticação
```bash
opencode auth list
```

### Teste completo
```bash
opencode auth list
./scripts/server/start-opencode-server.sh
curl http://100.73.193.45:4096/global/health
```
