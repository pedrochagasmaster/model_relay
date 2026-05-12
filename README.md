# model_relay

Servidor OpenCode pessoal acessível via rede local ou Tailnet, sem exposição pública.

## O que é

Este projeto permite rodar um servidor [OpenCode](https://opencode.ai) em um notebook pessoal (Linux/macOS/WSL) e acessá-lo de forma segura a partir de um notebook corporativo via SSH tunnel (mesma rede WiFi) ou Tailscale, sem expor nada na internet pública.

**Diagrama do fluxo:**

```
┌─────────────────────┐         Tailnet (privado)         ┌─────────────────────┐
│   Notebook Pessoal  │ ◄────────────────────────────────► │ Notebook Corporativo│
│   (servidor)        │    100.x.y.z:4096                │ (cliente)           │
│                     │                                   │                     │
│  ┌───────────────┐  │                                   │  ┌───────────────┐  │
│  │ opencode serve│  │                                   │  │ CLI ou Agent  │  │
│  │ --hostname    │  │                                   │  └───────────────┘  │
│  │ 100.x.y.z     │  │                                   │                     │
│  └───────────────┘  │                                   │  ┌───────────────┐  │
│         ▲           │                                   │  │ SSH tunnel    │  │
│         │ bind      │                                   │  │ (fallback)    │  │
│   Tailnet IP        │                                   │  └───────────────┘  │
│   (não 0.0.0.0)     │                                   │                     │
└─────────────────────┘                                   └─────────────────────┘
```

## Modos de Operação

### Servidor: `serve` vs `web`

| Comando | Uso | Acesso remoto CLI |
|---------|-----|-------------------|
| `opencode serve` | Headless/API server | Sim |
| `opencode web` | Browser UI apenas | Não |

Use `opencode serve` para permitir conexões do CLI remoto. O modo `web` continua útil apenas para a interface no navegador.

### Cliente: Como conectar

Do notebook corporativo, use:

```powershell
# 1. Inicie o tunnel SSH (mantenha aberto)
ssh -N -L 4096:127.0.0.1:4096 pedro@192.168.15.17

# 2. Em outro terminal, conecte o CLI ao servidor
opencode attach http://127.0.0.1:4096
```

## Setup Rápido

### 1. Notebook Servidor (pessoal)

```bash
# Clone o repositório
git clone https://github.com/pedro-chagas/model_relay.git
cd model_relay

# Descubra seu ambiente
./scripts/server/check-server-env.sh

# Configure
export OPENCODE_HOST="100.73.193.45"  # seu IP Tailnet
export OPENCODE_PORT="4096"
export OPENCODE_SERVER_MODE="serve"
export OPENCODE_SERVER_PASSWORD="senha-muito-segura-aqui"

# Inicie o servidor
./scripts/server/start-opencode-server.sh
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
# Conecte o CLI ao servidor remoto
opencode attach http://127.0.0.1:4096

# Agora você está usando o OpenCode do servidor pessoal
```

## Como funciona

1. **Servidor** roda `opencode serve` em `127.0.0.1:4096` ou no IP Tailnet configurado.
2. **SSH tunnel** conecta a porta local do corporativo à porta do servidor.
3. **CLI remoto** usa `opencode attach` para se conectar ao tunnel.
4. **API calls** fluem: CLI corp -> localhost:4096 -> SSH tunnel -> servidor:4096.

## Por que não `opencode web`?

`opencode web` serve a interface web e responde HTML em rotas que o cliente remoto precisa ler como JSON. Isso causa erros como:

```text
config.providers: SyntaxError: JSON Parse error: Unrecognized token '<'
```

Use `opencode serve` no servidor e `opencode attach` no cliente.

## Validação

### Verificar que o servidor retorna JSON:

```bash
curl http://127.0.0.1:4096/config/providers
```

Deve retornar JSON com a configuração dos providers, não HTML.

### Verificar que o attach funciona:

```powershell
opencode attach http://127.0.0.1:4096
```

## Como Parar

**Servidor:**
```bash
pkill -f "opencode serve"
```

**Tunnel SSH:**
Pressione `Ctrl+C` na janela do tunnel.

### Senha/Autenticação

O servidor OpenCode suporta `OPENCODE_SERVER_PASSWORD` para HTTP basic auth. Mesmo com senha, mantenha:

1. **Tailnet privada:** apenas dispositivos autorizados na sua tailnet acessam
2. **Tailscale ACLs:** restrinja quais dispositivos falam com quais
3. **Bind no IP Tailnet:** não exposto em outras interfaces

Se precisar de autenticação adicional, considere:
- Colocar nginx com basic auth na frente
- Usar SSH tunnel
- Restringir via Tailscale ACLs

## Validação de Segurança

```bash
# No notebook servidor, verifique em quais interfaces o serviço escuta
sudo ss -ltnp | grep opencode

# Deve mostrar apenas: 100.x.y.z:4096 (não 0.0.0.0:4096)

# Teste de fora da Tailnet (deve falhar)
curl -v http://$(curl -s ifconfig.me):4096

# Teste de dentro da Tailnet (deve funcionar)
curl -v http://100.73.193.45:4096
```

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
