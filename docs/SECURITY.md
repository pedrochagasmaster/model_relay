# SECURITY.md - Considerações de Segurança

## Ameaças e Mitigações

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           MODEL THREAT                                      │
├─────────────────────────────────────────────────────────────────────────────┤
│  1. Exposição pública não intencional                                       │
│  2. Acesso não autorizado na Tailnet                                        │
│  3. Sniffing de tráfego dentro da Tailnet                                   │
│  4. Comprometimento do notebook servidor                                    │
│  5. Corporate policy violations                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Por que não "0.0.0.0"

Bind em `0.0.0.0` significa "escute em todas as interfaces de rede disponíveis":

```bash
# PERIGOSO - expõe em todas as redes
opencode serve --hostname 0.0.0.0 --port 4096

# SEGURO - expõe apenas na Tailnet
opencode serve --hostname 100.73.193.45 --port 4096
```

### Interfaces típicas de um notebook:

| Interface | Risco se exposto |
|-----------|------------------|
| `eth0` / `en0` | Rede corporativa ou doméstica |
| `wlan0` / `Wi-Fi` | WiFi pública, cafes, aeroportos |
| `docker0` | Containers locais |
| `tailscale0` | ✅ **Apenas esta é segura** |

**OpenCode não tem opção de interface**, então usamos `--hostname` com o IP Tailnet, que efetivamente binda apenas na interface Tailscale.

## Por que não Tailscale Funnel

Tailscale Funnel expõe serviços na **internet pública**:

```bash
# NÃO USE - expõe publicamente
tailscale funnel 4096

# Resultado: seu-servico.tailxyz.ts.net acessível de qualquer lugar
```

**Problemas:**
1. Quebra o requisito de "sem exposição pública"
2. Adiciona ataque surface (DDoS, scanning, etc.)
3. Pode violar políticas corporativas
4. Tailscale logs podem reter metadados de acesso

## Autenticação e Autorização

### OpenCode Nativo

Os comandos `opencode serve` e `opencode web` aceitam `OPENCODE_SERVER_PASSWORD` para HTTP basic auth. A segurança ainda depende de:

1. **Tailnet como VPN:** apenas dispositivos autorizados acessam
2. **Tailscale ACLs:** controle granular de quem fala com quem
3. **IP específico:** bind no IP Tailnet, não em todas interfaces

### Tailscale ACLs (Recomendado)

Restrinja quais dispositivos podem acessar o servidor OpenCode:

```json
// tailscale ACL policy (acls.hujson)
{
  "acls": [
    // Permitir apenas notebook corporativo específico
    {
      "action": "accept",
      "src": ["pedro-corp-notebook"],
      "dst": ["tracking-despesas:4096"]
    },
    // Bloquear tudo por padrão
    {
      "action": "accept",
      "src": ["*"],
      "dst": ["*:*"]
    }
  ],
  "nodeAttrs": [
    {
      "target": ["tracking-despesas"],
      "attr": ["funnel:off"]
    }
  ]
}
```

Aplique em: https://login.tailscale.com/admin/acls

### Nginx + Basic Auth (Opcional)

Se precisar de autenticação HTTP adicional:

```nginx
# /etc/nginx/sites-available/opencode-relay
server {
    listen 127.0.0.1:8080;
    
    location / {
        auth_basic "OpenCode Relay";
        auth_basic_user_file /etc/nginx/.htpasswd;
        
        proxy_pass http://100.73.193.45:4096;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

Crie usuário/senha:
```bash
sudo htpasswd -c /etc/nginx/.htpasswd pedro
```

## Como Revogar Acesso

### Remover dispositivo da Tailnet

1. Acesse https://login.tailscale.com/admin/machines
2. Encontre o dispositivo
3. Clique em "Remove..."

O dispositivo perde imediatamente acesso a todos os recursos da tailnet.

### Rotacionar chaves

Se suspeitar de comprometimento:

```bash
# Forçar reautenticação de um dispositivo
sudo tailscale up --force-reauth

# Ou revogar via admin console
# https://login.tailscale.com/admin/machines > "Disable key expiry"
```

## Riscos de Corporate Policy

### Cenários de Bloqueio

| Sistema | Possível bloqueio | Mitigação |
|---------|-------------------|-----------|
| Tailscale | UDP 41641 bloqueado | Use DERP relays (fallback TCP 443) |
| PowerShell | ExecutionPolicy | `Set-ExecutionPolicy -Scope Process RemoteSigned` |
| Browser | Proxy corporativo | Configure exceção para IP Tailnet |
| SSH | Porta 22 bloqueada | Use SSH em porta alternativa ou tunnel reverso |

### Alternativa: SSH Tunnel

Se Tailscale for bloqueado no corporativo:

```powershell
# No notebook corporativo
ssh -N -L 4096:127.0.0.1:4096 pedro@100.73.193.45
# Acesse: http://127.0.0.1:4096
```

O tráfego passa por SSH (tipicamente permitido) em vez de Tailscale UDP.

## Validação de Segurança

### Checklist de Implantação

```bash
# 1. Verifique bind correto
sudo ss -ltnp | grep opencode
# ESPERADO: 100.x.y.z:4096 (NÃO 0.0.0.0:4096)

# 2. Teste de fora da Tailnet (deve falhar)
curl -v --connect-timeout 5 http://$(curl -s ifconfig.me):4096
# ESPERADO: Connection timeout

# 3. Teste de dentro da Tailnet (deve funcionar)
curl -v http://100.73.193.45:4096
# ESPERADO: HTTP 200 ou redirect para UI

# 4. Verifique Tailscale ACLs estão ativas
tailscale status --json | jq '.Self.Capabilities'
# ESPERADO: Sem "funnel"

# 5. Confirme Funnel desabilitado
sudo tailscale funnel status
# ESPERADO: "No funnel configured"
```

### Scanner de Segurança Rápido

```bash
#!/bin/bash
# scripts/security-scan.sh

echo "=== Security Scan ==="

# Check 1: Bind correto
echo "[1] Checking bind address..."
BIND=$(sudo ss -ltnp | grep opencode | awk '{print $4}')
if echo "$BIND" | grep -q "0.0.0.0"; then
    echo "❌ FAIL: Binding to 0.0.0.0"
    exit 1
elif echo "$BIND" | grep -q "100\."; then
    echo "✅ PASS: Binding to Tailnet IP"
else
    echo "⚠️ WARN: Unexpected bind: $BIND"
fi

# Check 2: Tailscale status
echo "[2] Checking Tailscale..."
if tailscale status | grep -q "Connected"; then
    echo "✅ PASS: Tailscale connected"
else
    echo "❌ FAIL: Tailscale not connected"
    exit 1
fi

# Check 3: Funnel status
echo "[3] Checking Funnel..."
if tailscale funnel status 2>/dev/null | grep -q "No funnel"; then
    echo "✅ PASS: Funnel not configured"
else
    echo "⚠️ WARN: Funnel might be active"
fi

echo "=== Scan Complete ==="
```

## Incident Response

### Se suspeitar de exposição não intencional

1. **Imediato:** Pare o servidor
   ```bash
   pkill -f "opencode (serve|web)"
   ```

2. **Verifique:** Confirme o que estava exposto
   ```bash
   sudo ss -ltnp | grep opencode
   sudo tailscale funnel status
   ```

3. **Revogue:** Remova dispositivos suspeitos da tailnet
   - https://login.tailscale.com/admin/machines

4. **Rotacione:** Troque quaisquer credenciais que possam ter vazado

5. **Documente:** Registre o incidente para análise posterior

## Referências

- [Tailscale Security](https://tailscale.com/security)
- [Tailscale ACLs](https://tailscale.com/kb/1018/acls)
- [Tailscale Funnel](https://tailscale.com/kb/1223/funnel)
- [OpenCode Security](https://docs.opencode.ai/security)
