#!/usr/bin/env bash
# Sobe a stack com rebuild do backend (imagens alinhadas ao código atual).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "==> docker compose build backend (com cache; use --no-cache se precisar limpar)"
docker compose build backend

echo "==> docker compose up (recria containers)"
docker compose up -d --force-recreate

echo "OK. API: http://localhost:${BACKEND_HOST_PORT:-4010}  |  Web: http://localhost:${FRONTEND_HOST_PORT:-5173}"
