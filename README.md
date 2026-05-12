# model_relay

Servidor OpenCode pessoal acessível via Tailnet, sem exposição pública.

## O que é

Este projeto permite rodar um servidor [OpenCode](https://opencode.ai) em um notebook pessoal (Linux/macOS/WSL) e acessá-lo de forma segura a partir de um notebook corporativo via [Tailscale](https://tailscale.com), sem expor nada na internet pública.

**Diagrama do fluxo:**

```
┌─────────────────────┐         Tailnet (privado)         ┌─────────────────────┐
│   Notebook Pessoal  │ ◄──────────────────────────────── │ Notebook Corporativo│
│   (servidor)        │    100.x.y.z:4096                │ (cliente)           │
│                     │                                   │                     │
│  ┌───────────────┐  │                                   │  ┌───────────────┐  │
│  │opencode serve │  │                                   │  │ CLI ou Agent  │  │
│  │ --hostname    │  │                                   │  │   ou Agent    │  │
│  │ 100.x.y.z     │  │                                   │  └───────────────┘  │
│  └───────────────┘  │                                   │                     │
│         ▲           │                                   │  ┌───────────────┐  │
│         │ bind      │                                   │  │  SSH tunnel   │  │
│   Tailnet IP        │                                   │  │  (fallback)   │  │
│   (não 0.0.0.0)     │                                   │  └───────────────┘  │
└─────────────────────┘                                   └─────────────────────┘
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

### 2. Notebook Corporativo

```powershell
# Clone o repositório
git clone https://github.com/pedro-chagas/model_relay.git
cd model_relay

# Descubra seu ambiente
.\scripts\corp\check-corp-env.ps1

# Acesse diretamente via Tailnet
.\scripts\corp\connect-opencode.ps1 -ServerHost "100.73.193.45" -OpenBrowser

# Ou use SSH tunnel se necessário
.\scripts\corp\connect-opencode.ps1 -ServerHost "100.73.193.45" -UseSshTunnel -SshUser "pedro" -OpenBrowser
```

## Decisões de Arquitetura

### Acesso Direto vs SSH Tunnel

| Cenário | Método | Quando usar |
|---------|--------|-------------|
| Tailscale OK nos dois | Acesso direto | Padrão. Mais simples, menos overhead. |
| Corporate bloqueia Tailscale | SSH tunnel | Quando Tailscale não conecta no corp. |
| Firewall restritivo no corp | SSH tunnel | Quando portas locais são bloqueadas. |
| Política de segurança | SSH tunnel | Quando equipe de segurança prefere SSH. |

**Nota:** Para usar `opencode-remote` com `OPENCODE_API_URL`, o servidor precisa rodar em modo `serve`. O modo `web` continua útil para abrir a interface no navegador, mas ele responde HTML e faz o cliente remoto falhar ao tentar parsear JSON.

**Nota:** A segurança principal vem de:
1. Bind no IP Tailnet específico (não 0.0.0.0)
2. Tailnet é uma rede privada criptografada
3. Controle de acesso via Tailscale ACLs
4. `OPENCODE_SERVER_PASSWORD` habilita HTTP basic auth em `serve` e `web`

### Por que não 0.0.0.0?

Bind em 0.0.0.0 exporia o serviço em todas as interfaces de rede, incluindo:
- WiFi pública
- Ethernet corporativa
- Qualquer rede que o notebook esteja conectado

Bind no IP Tailnet (100.x.x.x) garante que só dispositivos na sua tailnet podem alcançar o serviço.

### Por que não Tailscale Funnel?

Funnel expõe o serviço na internet pública via um endpoint *.ts.net. Isso:
- Quebra o requisito de "sem exposição pública"
- Adiciona ataque surface desnecessário
- Pode violar políticas corporativas

## Como Parar o Servidor

No notebook servidor, pressione `Ctrl+C` no terminal onde o servidor está rodando.

Para garantir que não há processos órfãos:

```bash
pkill -f "opencode (serve|web)"
```

## Como Trocar Porta e Senha

### Porta

```bash
export OPENCODE_PORT="4097"  # ou qualquer porta livre
./scripts/server/start-opencode-server.sh
```

### Senha/Autenticação

O servidor OpenCode suporta `OPENCODE_SERVER_PASSWORD` para HTTP basic auth. Mesmo com senha, mantenha:

1. **Tailnet privada:** apenas dispositivos autorizados na sua tailnet acessam
2. **Tailscale ACLs:** você pode restringir quais dispositivos falam com quais
3. **Bind no IP Tailnet:** não exposto em outras interfaces

Se precisar de autenticação adicional, considere:
- Colocar nginx com basic auth na frente
- Usar SSH tunnel (o tunelamento SSH é autenticado)
- Restringir via Tailscale ACLs

## Validação de Segurança

Para confirmar que nada está exposto publicamente:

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

Este projeto foi criado para um ambiente específico:

| Componente | Valor Descoberto |
|------------|------------------|
| OS Servidor | Ubuntu 22.04 LTS |
| Shell | zsh |
| Tailscale | 1.96.4 (instalado) |
| Tailnet IP | 100.73.193.45 |
| MagicDNS | tracking-despesas.tail3e8d7c.ts.net |
| OpenCode | 1.2.15 (instalado) |
| Portas livres | 4096, 4097, 8080, 3000 |
| Auth OpenCode | OpenCode Go API + OpenAI/Groq env vars |

## Licença

MIT - Use por sua conta e risco. Valide segurança antes de usar em produção.
