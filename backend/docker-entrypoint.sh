#!/bin/sh
set -e
cd /app

# Deve coincidir com dev.exs (code_reloader) e com o ENV do Dockerfile/compose.
export PHX_IN_DOCKER="${PHX_IN_DOCKER:-true}"

mix deps.get

# Volume _build pode ter artefactos compilados sem PHX_IN_DOCKER → mismatch compile_env.
if [ "$PHX_IN_DOCKER" = "true" ]; then
  mix clean --quiet 2>/dev/null || mix clean
fi
mix compile

mix ecto.create 2>/dev/null || true
mix ecto.migrate

exec mix phx.server
