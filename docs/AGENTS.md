# AGENTS.md - Instruções para Agentes Futuros

## Propósito

Este documento orienta agentes de IA (como Claude, Codex, etc.) a operarem este projeto de forma segura e eficaz.

## Princípios Fundamentais

### 1. Descubra Antes de Agir

**NUNCA assuma:**
- Sistema operacional (Linux, Windows, macOS, WSL)
- Shell disponível (bash, zsh, fish, PowerShell, cmd)
- Package manager (apt, brew, yum, choco, winget)
- Paths de instalação padrão
- Versões de software

**SEMPRE execute primeiro:**
```bash
# Linux/macOS
./scripts/server/check-server-env.sh

# Windows
.\scripts\corp\check-corp-env.ps1
```

### 2. Validação Idempotente

Preferir comandos que podem ser executados múltiplas vezes sem efeitos colaterais:

```bash
# BOM: verifica antes de criar
if [ ! -d "$DIR" ]; then mkdir -p "$DIR"; fi

# BOM: uso de flags idempotentes
tailscale up --authkey=...  # seguro repetir

# EVITE: comandos destrutivos sem confirmação
rm -rf /importante  # NUNCA
```

### 3. Confirmação Antes de Mudanças Críticas

**Sempre peça confirmação explícita antes de:**
- Instalar pacotes de sistema
- Modificar firewall (ufw, iptables, Windows Firewall)
- Alterar configurações de rede
- Criar usuários ou chaves SSH
- Expor serviços (mesmo que pretendido ser privado)

Template de confirmação:
```
Vou executar: [comando específico]
Impacto: [o que muda]
Confirma? (sim/não)
```

### 4. Segurança de Segredos

**NUNCA:**
- Commite senhas, tokens, ou chaves em arquivos
- Escreva segredos em logs ou saída padrão
- Armazene credenciais em variáveis globais desnecessariamente

**SEMPRE:**
- Use `.env` para segredos locais (já está no `.gitignore`)
- Prefira variáveis de ambiente sobre arquivos
- Use argumentos de linha de comando para scripts quando apropriado
- Valide que `.env` está no `.gitignore` antes de criar

### 5. Documentação de Decisões

Quando modificar algo, registre em um destes lugares:

| Tipo de decisão | Onde registrar |
|-----------------|----------------|
| Mudança de comportamento | README.md |
| Descoberta de ambiente | Comentário no script + LOG.md |
| Quebra de compatibilidade | CHANGELOG.md ou README.md |
| Configuração específica | Arquivo `.env` local (não commitado) |

### 6. Scripts Pequenos e Auditáveis

- Cada script deve ter **uma responsabilidade clara**
- Limite a 100-150 linhas quando possível
- Use funções com nomes descritivos
- Inclua comentários explicando o "porquê", não só o "o quê"
- Saída deve ser legível para humanos

## Checklist de Operação

Antes de qualquer alteração:

- [ ] Descobriu ambiente com scripts de check?
- [ ] Confirmou que Tailscale está conectado?
- [ ] Validou que a porta desejada está livre?
- [ ] Verificou que OpenCode está instalado e autenticado?
- [ ] Confirmou com usuário antes de instalar algo?

Durante alterações:

- [ ] Comandos são idempotentes?
- [ ] Erros são tratados com mensagens úteis?
- [ ] Nenhum segredo foi logado?
- [ ] Script pode ser interrompido (Ctrl+C) sem deixar estado inconsistente?

Após alterações:

- [ ] Validou que o serviço funciona?
- [ ] Confirmou que não está exposto em 0.0.0.0?
- [ ] Documentou decisões no arquivo apropriado?
- [ ] Atualizou este documento se aprendeu algo novo?

## Padrões de Código

### Bash

```bash
#!/usr/bin/env bash
set -euo pipefail  # strict mode

# Variáveis com valores padrão
VAR="${VAR:-default}"

# Funções com nomes descritivos
get_tailnet_ip() {
    tailscale ip -4 | head -1
}

# Checagem de dependências
command -v tool >/dev/null 2>&1 || {
    echo "ERROR: tool not found"
    exit 1
}

# Mensagens de erro úteis
if [ -z "${REQUIRED_VAR:-}" ]; then
    echo "ERROR: REQUIRED_VAR is not set"
    echo "Set it with: export REQUIRED_VAR=value"
    exit 1
fi
```

### PowerShell

```powershell
$ErrorActionPreference = "Stop"

# Parâmetros tipados
param(
    [Parameter(Mandatory = $true)]
    [string]$ServerHost,
    [int]$Port = 4096
)

# Validação de dependências
$tool = Get-Command tool -ErrorAction SilentlyContinue
if ($null -eq $tool) {
    throw "tool not found in PATH"
}

# Testes de conectividade
$result = Test-NetConnection -ComputerName $host -Port $port
if (-not $result.TcpTestSucceeded) {
    throw "Connection failed"
}
```

## Armadilhas Comuns

### OpenCode server

- Para clientes remotos (`OPENCODE_API_URL`), use `opencode serve`, não `opencode web`
- `OPENCODE_SERVER_PASSWORD` habilita HTTP basic auth
- Bind em `--hostname` requer IP específico, não "tailnet"
- `--port 0` escolhe porta aleatória (evite, use porta explícita)

### Tailscale

- `tailscale up` pode requerer autenticação via browser
- IP Tailnet é estável por máquina, mas verifique
- MagicDNS pode ter delay de propagação

### Rede

- Firewalls corporativos podem bloquear Tailscale UDP
- Portas < 1024 requerem privilégios elevados
- `0.0.0.0` é perigoso - sempre use IP específico

## Quando Pedir Ajuda Humana

Interrompa e pergunte quando:

1. **Ambiente inesperado:** OS desconhecido, shell estranho, paths não padrão
2. **Conflito de porta:** Porta desejada ocupada por serviço desconhecido
3. **Tailscale não conecta:** Erros de autenticação ou rede
4. **Firewall bloqueia:** Não consegue abrir portas mesmo com privilégios
5. **Corporate policy:** Mensagens indicando bloqueio de software
6. **Segurança incerta:** Qualquer dúvida sobre exposição de serviço

Template de pedido de ajuda:
```
Encontrei: [descrição do problema]
Contexto: [o que descobriu sobre o ambiente]
Opções: [2-3 caminhos possíveis]
Recomendo: [sua sugestão com justificativa]
Confirma qual caminho?
```

## Referências

- [Tailscale Docs](https://tailscale.com/kb)
- [OpenCode Docs](https://docs.opencode.ai)
- [README.md](../README.md) - Visão geral do projeto
- [SECURITY.md](SECURITY.md) - Considerações de segurança
- [TROUBLESHOOTING.md](TROUBLESHOOTING.md) - Problemas conhecidos
