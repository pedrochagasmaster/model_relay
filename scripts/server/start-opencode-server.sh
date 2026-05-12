#!/usr/bin/env bash
#
# start-opencode-server.sh - Inicia servidor OpenCode no IP Tailnet
#
# Uso:
#   export OPENCODE_HOST="100.x.y.z"  # opcional - auto-detecta
#   export OPENCODE_PORT="4096"       # opcional - padrão 4096
#   ./start-opencode-server.sh
#

set -euo pipefail

# -----------------------------------------------------------------------------
# Configuração
# -----------------------------------------------------------------------------

PORT="${OPENCODE_PORT:-4096}"
HOST="${OPENCODE_HOST:-}"
MODE="${OPENCODE_SERVER_MODE:-serve}"
PASSWORD="${OPENCODE_SERVER_PASSWORD:-}"

# -----------------------------------------------------------------------------
# Banner
# -----------------------------------------------------------------------------

echo "=========================================="
echo "model_relay :: Start OpenCode Server"
echo "=========================================="
echo ""

# -----------------------------------------------------------------------------
# Validações
# -----------------------------------------------------------------------------

# Verificar opencode instalado
if ! command -v opencode >/dev/null 2>&1; then
    echo "❌ ERROR: opencode not found in PATH."
    echo ""
    echo "Instale o OpenCode primeiro:"
    echo "  npm install -g opencode"
    echo ""
    echo "Ou visite: https://opencode.ai/download"
    exit 1
fi

echo "✅ OpenCode encontrado: $(opencode --version 2>/dev/null | head -1)"

# Verificar tailscale instalado (opcional mas recomendado)
if ! command -v tailscale >/dev/null 2>&1; then
    echo "⚠️  WARNING: tailscale not found in PATH."
    echo "   Recomendado para segurança. Instale: https://tailscale.com/download"
    echo ""
    echo "Continuando com HOST manual..."
    echo ""
else
    echo "✅ Tailscale encontrado: $(tailscale version 2>/dev/null | head -1)"
fi

# Auto-detectar IP Tailnet se não configurado
if [ -z "$HOST" ]; then
    if command -v tailscale >/dev/null 2>&1; then
        echo ""
        echo "🔍 Auto-detectando IP Tailnet..."
        DETECTED_IP=$(tailscale ip -4 2>/dev/null | head -n 1 || true)

        if [ -n "$DETECTED_IP" ]; then
            HOST="$DETECTED_IP"
            echo "✅ IP Tailnet detectado: $HOST"
        else
            echo "❌ ERROR: Não foi possível detectar IP Tailnet."
            echo ""
            echo "Possíveis causas:"
            echo "  - Tailscale não está conectado"
            echo "  - Tailscale service não está rodando"
            echo ""
            echo "Soluções:"
            echo "  1. Conecte o Tailscale: sudo tailscale up"
            echo "  2. Ou defina manualmente: export OPENCODE_HOST='100.x.y.z'"
            exit 1
        fi
    else
        echo "❌ ERROR: OPENCODE_HOST não configurado e Tailscale não encontrado."
        echo ""
        echo "Defina manualmente:"
        echo "  export OPENCODE_HOST='100.x.y.z'  # seu IP Tailnet"
        exit 1
    fi
else
    echo "✅ Usando OPENCODE_HOST configurado: $HOST"
fi

# Validar formato do IP (básico)
if [[ ! "$HOST" =~ ^100\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]] && \
   [[ ! "$HOST" =~ \.ts\.net\.?$ ]]; then
    echo "⚠️  WARNING: HOST não parece ser um IP Tailnet (100.x.x.x) nem MagicDNS (*.ts.net)"
    echo "   HOST configurado: $HOST"
    echo "   Continuando mesmo assim..."
    echo ""
fi

# Verificar porta
if ! [[ "$PORT" =~ ^[0-9]+$ ]] || [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
    echo "❌ ERROR: Porta inválida: $PORT"
    echo "   Use uma porta entre 1 e 65535"
    exit 1
fi

# Verificar se porta está livre
if command -v ss >/dev/null 2>&1; then
    if ss -ltn 2>/dev/null | awk '{print $4}' | grep -q ":${PORT}$"; then
        echo "❌ ERROR: Porta $PORT já está em uso."
        echo ""
        echo "Veja quem está usando:"
        echo "  sudo lsof -i :$PORT"
        echo ""
        echo "Ou use outra porta:"
        echo "  export OPENCODE_PORT=4097"
        exit 1
    fi
fi

if [[ "$MODE" != "serve" ]] && [[ "$MODE" != "web" ]]; then
    echo "❌ ERROR: OPENCODE_SERVER_MODE inválido: $MODE"
    echo "   Use 'serve' para API headless ou 'web' para a interface web"
    exit 1
fi

# Nota sobre senha
echo ""
if [ -n "$PASSWORD" ]; then
    echo "ℹ️  OPENCODE_SERVER_PASSWORD está configurado."
    echo "   OpenCode habilitará HTTP basic auth no servidor."
    echo "   Segurança adicional: bind no IP Tailnet + Tailscale ACLs."
else
    echo "ℹ️  OPENCODE_SERVER_PASSWORD não configurado."
    echo "   O servidor ficará sem HTTP basic auth."
    echo "   Segurança restante: bind no IP Tailnet + Tailscale ACLs."
    echo ""
    echo "   Se precisar de autenticação adicional, use:"
    echo "   - SSH tunnel (scripts/corp/connect-opencode.ps1 -UseSshTunnel)"
    echo "   - Nginx + basic auth (veja docs/SECURITY.md)"
fi

# -----------------------------------------------------------------------------
# Resumo
# -----------------------------------------------------------------------------

echo ""
echo "=========================================="
echo "Configuração do Servidor"
echo "=========================================="
echo "Host:     $HOST"
echo "Port:     $PORT"
echo "URL:      http://$HOST:$PORT"
echo "Mode:     $MODE"
echo "=========================================="
echo ""

# -----------------------------------------------------------------------------
# Iniciar servidor
# -----------------------------------------------------------------------------

if [ "$MODE" = "serve" ]; then
    echo "🚀 Iniciando OpenCode API server..."
    echo "   Uso recomendado para opencode remoto e OPENCODE_API_URL"
else
    echo "🚀 Iniciando OpenCode web server..."
    echo "   Uso recomendado para acesso via browser"
fi
echo "   Pressione Ctrl+C para parar"
echo ""

# Execução com trap para limpeza
 cleanup() {
    echo ""
    echo "🛑 Servidor interrompido."
    exit 0
}
trap cleanup INT TERM

# Iniciar opencode
exec opencode "$MODE" --hostname "$HOST" --port "$PORT"
