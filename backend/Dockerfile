FROM elixir:1.18-alpine

RUN apk add --no-cache build-base git openssl curl

WORKDIR /app

COPY mix.exs mix.lock ./
RUN mix local.hex --force && mix local.rebar --force && mix deps.get && mix deps.compile

COPY docker-entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

COPY . .

# Mesmo valor que no docker-compose em runtime, senão o Endpoint falha
# (compile_env: code_reloader true na build vs false no run).
ENV MIX_ENV=dev \
    PHX_SERVER=true \
    PHX_IN_DOCKER=true \
    LANG=C.UTF-8

RUN mix compile

EXPOSE 4000

ENTRYPOINT ["/entrypoint.sh"]
