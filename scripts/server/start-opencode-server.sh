#!/usr/bin/env bash
#
# start-opencode-server.sh - Inicia servidor OpenCode no IP Tailnet
#
# Uso:
#   export OPENCODE_HOST="100.x.y.z"  # opcional - auto-detecta
#   export OPENCODE_PORT="4096"       # opcional - padrão 4096
#   export OPENCODE_SERVER_MODE="serve" # opcional - serve ou web
#   ./start-opencode-server.sh
#

set -euo pipefail

PORT="${OPENCODE_PORT:-4096}"
HOST="${OPENCODE_HOST:-}"
MODE="${OPENCODE_SERVER_MODE:-serve}"
PASSWORD="${OPENCODE_SERVER_PASSWORD:-}"

echo "=========================================="
echo "model_relay :: Start OpenCode Server"
echo "=========================================="
echo ""

if ! command -v opencode >/dev/null 2>&1; then
    echo "❌ ERROR: opencode not found in PATH."
    exit 1
fi

echo "✅ OpenCode encontrado: $(opencode --version 2>/dev/null | head -1)"

if [ -z "$HOST" ]; then
    if command -v tailscale >/dev/null 2>&1; then
        DETECTED_IP=$(tailscale ip -4 2>/dev/null | head -n 1 || true)
        if [ -n "$DETECTED_IP" ]; then
            HOST="$DETECTED_IP"
        else
            echo "❌ ERROR: Não foi possível detectar IP Tailnet."
            exit 1
        fi
    else
        echo "❌ ERROR: OPENCODE_HOST não configurado e Tailscale não encontrado."
        exit 1
    fi
fi

if ! [[ "$PORT" =~ ^[0-9]+$ ]] || [ "$PORT" -lt 1 ] || [ "$PORT" -gt 65535 ]; then
    echo "❌ ERROR: Porta inválida: $PORT"
    exit 1
fi

if [[ "$MODE" != "serve" ]] && [[ "$MODE" != "web" ]]; then
    echo "❌ ERROR: OPENCODE_SERVER_MODE inválido: $MODE"
    echo "   Use 'serve' para API headless ou 'web' para a interface web"
    exit 1
fi

if [ -n "$PASSWORD" ]; then
    echo "ℹ️  OPENCODE_SERVER_PASSWORD está configurado."
else
    echo "ℹ️  OPENCODE_SERVER_PASSWORD não configurado."
fi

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

if [ "$MODE" = "serve" ]; then
    echo "🚀 Iniciando OpenCode API server..."
else
    echo "🚀 Iniciando OpenCode web server..."
fi
echo "   Pressione Ctrl+C para parar"
echo ""

cleanup() {
    echo ""
    echo "🛑 Servidor interrompido."
    exit 0
}
trap cleanup INT TERM

exec opencode "$MODE" --hostname "$HOST" --port "$PORT"
