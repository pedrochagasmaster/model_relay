#!/usr/bin/env bash
#
# check-server-env.sh - Verifica ambiente do notebook servidor
#
# Uso: ./check-server-env.sh
#

set -euo pipefail

echo "=========================================="
echo "model_relay :: Server Environment Check"
echo "=========================================="
echo ""

# -----------------------------------------------------------------------------
# Sistema Operacional
# -----------------------------------------------------------------------------
echo "[1/7] Sistema Operacional"
echo "----------------------------------------"

OS_TYPE="unknown"
OS_VERSION="unknown"
KERNEL="$(uname -r)"
ARCH="$(uname -m)"

if [ -f /etc/os-release ]; then
    source /etc/os-release
    OS_TYPE="$NAME"
    OS_VERSION="$VERSION_ID"
elif [[ "$OSTYPE" == "darwin"* ]]; then
    OS_TYPE="macOS"
    OS_VERSION="$(sw_vers -productVersion 2>/dev/null || echo 'unknown')"
else
    OS_TYPE="$(uname -s)"
fi

echo "OS:        $OS_TYPE"
echo "Version:   $OS_VERSION"
echo "Kernel:    $KERNEL"
echo "Arch:      $ARCH"
echo ""

# -----------------------------------------------------------------------------
# Shell
# -----------------------------------------------------------------------------
echo "[2/7] Shell"
echo "----------------------------------------"

SHELL_PATH="${SHELL:-unknown}"
SHELL_NAME=$(basename "$SHELL_PATH" 2>/dev/null || echo "unknown")

echo "Shell:     $SHELL_PATH"
echo "Name:      $SHELL_NAME"

if [ -n "${BASH_VERSION:-}" ]; then
    echo "Version:   Bash $BASH_VERSION"
elif [ -n "${ZSH_VERSION:-}" ]; then
    echo "Version:   Zsh $ZSH_VERSION"
else
    echo "Version:   unknown"
fi
echo ""

# -----------------------------------------------------------------------------
# Tailscale
# -----------------------------------------------------------------------------
echo "[3/7] Tailscale"
echo "----------------------------------------"

if command -v tailscale >/dev/null 2>&1; then
    TAILSCALE_VERSION=$(tailscale version 2>/dev/null | head -1 || echo "unknown")
    echo "Installed: YES"
    echo "Version:   $TAILSCALE_VERSION"
    echo ""

    echo "Status:"
    tailscale status 2>/dev/null || echo "  (not connected or error)"
    echo ""

    echo "Tailnet IPv4:"
    TAILNET_IP=$(tailscale ip -4 2>/dev/null | head -1 || echo "")
    if [ -n "$TAILNET_IP" ]; then
        echo "  $TAILNET_IP"
    else
        echo "  (not available - tailscale not connected?)"
    fi
    echo ""

    echo "MagicDNS Hostname:"
    DNS_NAME=$(tailscale status --json 2>/dev/null | grep -o '"DNSName": "[^"]*"' | head -1 | cut -d'"' -f4 || echo "")
    if [ -n "$DNS_NAME" ]; then
        echo "  $DNS_NAME"
    else
        echo "  (not available)"
    fi
else
    echo "Installed: NO"
    echo "Install:   https://tailscale.com/download"
fi
echo ""

# -----------------------------------------------------------------------------
# OpenCode
# -----------------------------------------------------------------------------
echo "[4/7] OpenCode"
echo "----------------------------------------"

if command -v opencode >/dev/null 2>&1; then
    OPENCODE_VERSION=$(opencode --version 2>/dev/null || echo "unknown")
    echo "Installed: YES"
    echo "Version:   $OPENCODE_VERSION"
    echo ""

    echo "Auth Status:"
    opencode auth list 2>/dev/null || echo "  (unable to check)"
    echo ""

    echo "Serve Command Available:"
    if opencode serve --help >/dev/null 2>&1; then
        echo "  YES"
    else
        echo "  NO or error"
    fi
    echo ""

    echo "Web Command Available:"
    if opencode web --help >/dev/null 2>&1; then
        echo "  YES"
    else
        echo "  NO or error"
    fi
else
    echo "Installed: NO"
    echo "Install:   npm install -g opencode"
    echo "           or: https://opencode.ai/download"
fi
echo ""

# -----------------------------------------------------------------------------
# Portas
# -----------------------------------------------------------------------------
echo "[5/7] Portas Comuns"
echo "----------------------------------------"

PORTS=(4096 4097 8080 3000 11434)

for port in "${PORTS[@]}"; do
    status="UNKNOWN"

    if command -v ss >/dev/null 2>&1; then
        if ss -ltn 2>/dev/null | awk '{print $4}' | grep -q ":${port}$"; then
            status="BUSY"
        else
            status="FREE"
        fi
    elif command -v lsof >/dev/null 2>&1; then
        if lsof -iTCP:"${port}" -sTCP:LISTEN >/dev/null 2>&1; then
            status="BUSY"
        else
            status="FREE"
        fi
    elif command -v netstat >/dev/null 2>&1; then
        if netstat -tln 2>/dev/null | awk '{print $4}' | grep -q ":${port}$"; then
            status="BUSY"
        else
            status="FREE"
        fi
    else
        status="CANNOT CHECK (need ss, lsof, or netstat)"
    fi

    printf "  Port %5s: %s\n" "$port" "$status"
done
echo ""

# -----------------------------------------------------------------------------
# Variáveis de Ambiente
# -----------------------------------------------------------------------------
echo "[6/7] Variáveis de Ambiente Configuradas"
echo "----------------------------------------"

ENV_VARS=("OPENCODE_HOST" "OPENCODE_PORT" "OPENCODE_SERVER_MODE" "OPENCODE_SERVER_PASSWORD" "OPENAI_API_KEY" "GROQ_API_KEY")

for var in "${ENV_VARS[@]}"; do
    value="${!var:-}"
    if [ -n "$value" ]; then
        if [[ "$var" == *"PASSWORD"* ]] || [[ "$var" == *"KEY"* ]]; then
            printf "  %-30s: [SET - hidden]\n" "$var"
        else
            printf "  %-30s: %s\n" "$var" "$value"
        fi
    else
        printf "  %-30s: [NOT SET]\n" "$var"
    fi
done
echo ""

# -----------------------------------------------------------------------------
# Recomendações
# -----------------------------------------------------------------------------
echo "[7/7] Recomendações"
echo "----------------------------------------"

RECOMMENDATIONS=""

if ! command -v tailscale >/dev/null 2>&1; then
    RECOMMENDATIONS+="- Instalar Tailscale: https://tailscale.com/download\n"
fi

if ! command -v opencode >/dev/null 2>&1; then
    RECOMMENDATIONS+="- Instalar OpenCode: npm install -g opencode\n"
fi

if [ -z "${TAILNET_IP:-}" ]; then
    RECOMMENDATIONS+="- Conectar Tailscale: sudo tailscale up\n"
fi

if ! ss -ltn 2>/dev/null | awk '{print $4}' | grep -q ":4096$"; then
    :  # porta 4096 está livre, ok
else
    RECOMMENDATIONS+="- Porta 4096 ocupada. Usar OPENCODE_PORT=4097\n"
fi

if [ -z "${OPENCODE_HOST:-}" ]; then
    if [ -n "${TAILNET_IP:-}" ]; then
        RECOMMENDATIONS+="- Configurar: export OPENCODE_HOST=$TAILNET_IP\n"
    fi
fi

if [ -z "$RECOMMENDATIONS" ]; then
    echo "✅ Ambiente parece pronto!"
    echo "   Próximo passo: ./scripts/server/start-opencode-server.sh"
else
    echo -e "$RECOMMENDATIONS"
fi

echo ""
echo "=========================================="
echo "Check completo."
echo "=========================================="
