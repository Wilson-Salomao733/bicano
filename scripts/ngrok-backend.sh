#!/usr/bin/env bash
# Expõe a API Phoenix (webhooks Asaas) na internet.
# Uso: na raiz do repo, `./scripts/ngrok-backend.sh`
# Depois cadastre no Asaas: https://<URL_DO_NGROK>/api/webhooks/asaas
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PORT=4010
if [[ -f .env ]]; then
  line="$(grep -E '^[[:space:]]*BACKEND_HOST_PORT=' .env | tail -1 || true)"
  if [[ -n "${line}" ]]; then
    PORT="${line#*=}"
    PORT="${PORT//[[:space:]]/}"
  fi
fi
echo "==> ngrok -> http://127.0.0.1:${PORT} (Phoenix /api/...)"
exec ngrok http "$PORT"
