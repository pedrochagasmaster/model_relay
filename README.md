# model_relay

Servidor OpenCode pessoal acessível via rede local ou Tailnet, sem exposição pública.

## O que é

Este projeto permite rodar um servidor [OpenCode](https://opencode.ai) em um notebook pessoal (Linux/macOS/WSL) e acessá-lo de forma segura a partir de um notebook corporativo via SSH tunnel (mesma rede WiFi) ou Tailscale, sem expor nada na internet pública.

**Diagrama do fluxo:**

```
┌─────────────────────┐         SSH Tunnel          ┌─────────────────────┐
│   Notebook Pessoal  │ ◄────────────────────────── │ Notebook Corporativo│
│   (servidor)        │    192.168.x.y:22           │ (cliente)           │
│                     │                             │                     │
│  ┌───────────────┐  │                             │  ┌───────────────┐  │
│  │ opencode serve│  │                             │  │ opencode      │  │
│  │ --hostname    │  │                             │  │ attach        │  │
│  │ 127.0.0.1     │  │                             │  └───────────────┘  │
│  └───────────────┘  │                             │                     │
│         ▲           │                             │  http://localhost   │
│         │ bind      │                             │  :4096 (via tunnel) │
│   localhost only    │                             │                     │
└─────────────────────┘                             └─────────────────────┘
```

## Modos de Operação

### Servidor: `serve` vs `web`

| Comando | Uso | Acesso remoto CLI |
|---------|-----|-------------------|
| `opencode serve` | Headless/API server | ✅ Sim (via `opencode attach`) |
| `opencode web` | Browser UI apenas | ❌ Não (retorna HTML em APIs) |

**⚠️ IMPORTANTE:** Use sempre `opencode serve` para permitir conexões do CLI remoto.

### Cliente: Como conectar

Do notebook corporativo, use:

```powershell
# 1. Inicie o tunnel SSH (mantenha aberto)
ssh -N -L 4096:127.0.0.1:4096 pedro@192.168.15.17

# 2. Em outro terminal, anexe o CLI ao servidor
opencode attach http://127.0.0.1:4096
```

## Setup Rápido

### 1. Notebook Servidor (pessoal)

```bash
# Clone o repositório
git clone https://github.com/pedro-chagas/model_relay.git
cd model_relay

# Inicie o servidor (já configurado para SSH tunnel)
./scripts/server/start-opencode-server.sh

# O servidor escuta em 127.0.0.1:4096 (localhost apenas)
# Acesso externo só via SSH tunnel
```

### 2. Notebook Corporativo (mesma rede WiFi)

```powershell
# Clone o repositório
git clone https://github.com/pedro-chagas/model_relay.git
cd model_relay

# Inicie o tunnel SSH
.\scripts\corp\connect-via-ssh-local.ps1 -ServerIp "192.168.15.17" -SshUser "pedro"

# Mantenha esta janela aberta!
```

**Em outra janela PowerShell:**

```powershell
# Anexe o CLI ao servidor remoto
opencode attach http://127.0.0.1:4096

# Agora você está usando o OpenCode do servidor pessoal
# com acesso a todos os models configurados lá (OpenAI, Groq, etc.)
```

## Como funciona

1. **Servidor** roda `opencode serve` em `127.0.0.1:4096` (apenas localhost)
2. **SSH tunnel** conecta porta local do corporativo (4096) à porta do servidor
3. **CLI remoto** usa `opencode attach` para se conectar ao tunnel
4. **API calls** fluem: CLI corp → localhost:4096 → SSH tunnel → servidor:4096

## Por que não `opencode web`?

O comando `opencode web` inicia um servidor que:
- Serve uma interface web (SPA - Single Page Application)
- Retorna HTML para todas as rotas não reconhecidas
- Não expõe APIs JSON necessárias para o CLI

Isso causa erros como:
```
config.providers: SyntaxError: JSON Parse error: Unrecognized token '<'
```

**Solução:** Use `opencode serve` (headless) no servidor e `opencode attach` no cliente.

## Validação

### Verificar que o servidor retorna JSON (não HTML):

```bash
# No servidor ou via tunnel
curl http://127.0.0.1:4096/config/providers

# Deve retornar JSON com a configuração dos providers
# NÃO deve retornar HTML
```

### Verificar que o attach funciona:

```powershell
# No corporativo com tunnel ativo
opencode attach http://127.0.0.1:4096

# Deve abrir interface interativa conectada ao servidor
```

## Como Parar

**Servidor:**
```bash
pkill -f "opencode serve"
```

**Tunnel SSH:**
Pressione `Ctrl+C` na janela do tunnel.

## Documentação Adicional

- [`docs/SETUP.md`](docs/SETUP.md) - Guia completo de instalação
- [`docs/AGENTS.md`](docs/AGENTS.md) - Instruções para agentes futuros
- [`docs/SECURITY.md`](docs/SECURITY.md) - Considerações de segurança
- [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) - Resolução de problemas

## Ambiente Descoberto (Exemplo)

| Componente | Valor |
|------------|-------|
| OS Servidor | Ubuntu 22.04 LTS |
| IP Local | 192.168.15.17 |
| OpenCode | 1.2.15 |
| Porta | 4096 |
| Auth | OpenAI, Groq, OpenCode Go |

## Licença

MIT - Use por sua conta e risco. Valide segurança antes de usar em produção.
