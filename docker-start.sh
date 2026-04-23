#!/usr/bin/env bash
# OpenClaw Docker Start — Script simplificado de inicialização
#
# Uso:
#   ./docker-start.sh [modo] [opções]
#
# Modos:
#   simple    — Inicia apenas o gateway (padrão). Ideal para testes rápidos.
#   full      — Inicia gateway + CLI (docker-compose.yml original).
#   dev       — Inicia em modo desenvolvimento com hot-reload.
#   prod      — Inicia com hardening de produção.
#   sandbox   — Inicia com sandbox habilitado.
#   stop      — Para todos os containers OpenClaw.
#   logs      — Mostra logs em tempo real.
#   build     — Rebuilda a imagem local.
#   status    — Mostra status dos containers.
#
# Exemplos:
#   ./docker-start.sh simple
#   ./docker-start.sh full --build
#   OPENCLAW_SANDBOX=1 ./docker-start.sh full
#   ./docker-start.sh dev
#   ./docker-start.sh stop
#   ./docker-start.sh logs

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_SIMPLE="$SCRIPT_DIR/docker-compose.simple.yml"
COMPOSE_FULL="$SCRIPT_DIR/docker-compose.yml"
COMPOSE_DEV="$SCRIPT_DIR/docker-compose.dev.yml"
COMPOSE_PROD="$SCRIPT_DIR/docker-compose.prod.yml"

MODE="${1:-simple}"
shift 2>/dev/null || true

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

info()  { echo -e "${BLUE}ℹ️  $*${NC}"; }
ok()    { echo -e "${GREEN}✅ $*${NC}"; }
warn()  { echo -e "${YELLOW}⚠️  $*${NC}"; }
error() { echo -e "${RED}❌ $*${NC}" >&2; }

# Verifica dependências
require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    error "Dependência não encontrada: $1"
    exit 1
  fi
}

require_cmd docker
if ! docker compose version >/dev/null 2>&1; then
  error "Docker Compose v2 não encontrado. Instale: https://docs.docker.com/compose/"
  exit 1
fi

# Gera token se não estiver definido
generate_token() {
  if [[ -z "${OPENCLAW_GATEWAY_TOKEN:-}" ]]; then
    if command -v openssl >/dev/null 2>&1; then
      export OPENCLAW_GATEWAY_TOKEN="$(openssl rand -hex 32)"
    elif command -v python3 >/dev/null 2>&1; then
      export OPENCLAW_GATEWAY_TOKEN="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
    else
      error "OPENCLAW_GATEWAY_TOKEN não está definido e não há openssl/python3 para gerar um."
      exit 1
    fi
    ok "Token gerado automaticamente: $OPENCLAW_GATEWAY_TOKEN"
    warn "Salve este token em ~/.openclaw/.env ou exporte-o para reuso futuro."
  fi
}

# Garante diretórios de config
ensure_dirs() {
  local config_dir="${OPENCLAW_CONFIG_DIR:-$HOME/.openclaw}"
  local workspace_dir="${OPENCLAW_WORKSPACE_DIR:-$HOME/.openclaw/workspace}"
  mkdir -p "$config_dir" "$workspace_dir"
}

# Mostra status
show_status() {
  info "Containers OpenClaw:"
  docker ps --filter "name=openclaw" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || true
}

# Build da imagem
do_build() {
  info "Buildando imagem openclaw:local..."
  DOCKER_BUILDKIT=1 docker build \
    --build-arg "OPENCLAW_EXTENSIONS=${OPENCLAW_EXTENSIONS:-}" \
    --build-arg "OPENCLAW_INSTALL_DOCKER_CLI=${OPENCLAW_INSTALL_DOCKER_CLI:-}" \
    -t "openclaw:local" \
    -f "$SCRIPT_DIR/Dockerfile" \
    "$SCRIPT_DIR"
  ok "Imagem buildada com sucesso."
}

# Modo simples (apenas gateway)
run_simple() {
  info "Modo: SIMPLE (apenas gateway)"
  ensure_dirs
  generate_token

  if [[ ! -f "$COMPOSE_SIMPLE" ]]; then
    error "Arquivo não encontrado: $COMPOSE_SIMPLE"
    exit 1
  fi

  docker compose -f "$COMPOSE_SIMPLE" up -d "$@"
  ok "Gateway iniciado em http://localhost:${OPENCLAW_GATEWAY_PORT:-18789}"
  info "Token: $OPENCLAW_GATEWAY_TOKEN"
  info "Logs: ./docker-start.sh logs"
}

# Modo full (gateway + CLI)
run_full() {
  info "Modo: FULL (gateway + CLI)"
  ensure_dirs
  generate_token

  if [[ ! -f "$COMPOSE_FULL" ]]; then
    error "Arquivo não encontrado: $COMPOSE_FULL"
    exit 1
  fi

  docker compose -f "$COMPOSE_FULL" up -d "$@"
  ok "Gateway iniciado em http://localhost:${OPENCLAW_GATEWAY_PORT:-18789}"
  info "Token: $OPENCLAW_GATEWAY_TOKEN"
}

# Modo dev
run_dev() {
  info "Modo: DEV (desenvolvimento com hot-reload)"
  ensure_dirs

  if [[ ! -f "$COMPOSE_DEV" ]]; then
    error "Arquivo não encontrado: $COMPOSE_DEV"
    exit 1
  fi

  docker compose -f "$COMPOSE_DEV" up -d "$@"
  ok "Dev container iniciado."
  info "Gateway: http://localhost:${OPENCLAW_GATEWAY_PORT:-18789}"
  info "UI Dev:  http://localhost:${OPENCLAW_UI_PORT:-5173}"
  info "Primeira vez? Rode: docker compose -f docker-compose.dev.yml logs -f openclaw-dev"
}

# Modo produção
run_prod() {
  info "Modo: PROD (hardening de produção)"
  ensure_dirs
  generate_token

  if [[ ! -f "$COMPOSE_FULL" ]] || [[ ! -f "$COMPOSE_PROD" ]]; then
    error "Arquivos compose não encontrados."
    exit 1
  fi

  docker compose -f "$COMPOSE_FULL" -f "$COMPOSE_PROD" up -d "$@"
  ok "Gateway iniciado em modo produção."
}

# Modo sandbox
run_sandbox() {
  info "Modo: SANDBOX (gateway com sandbox habilitado)"
  export OPENCLAW_SANDBOX=1
  export OPENCLAW_INSTALL_DOCKER_CLI=1
  ensure_dirs
  generate_token

  if [[ ! -f "$COMPOSE_FULL" ]]; then
    error "Arquivo não encontrado: $COMPOSE_FULL"
    exit 1
  fi

  docker compose -f "$COMPOSE_FULL" up -d "$@"
  ok "Gateway com sandbox iniciado."
}

# Para containers
do_stop() {
  info "Parando containers OpenClaw..."
  for compose in "$COMPOSE_SIMPLE" "$COMPOSE_FULL" "$COMPOSE_DEV" "$COMPOSE_PROD"; do
    if [[ -f "$compose" ]]; then
      docker compose -f "$compose" down 2>/dev/null || true
    fi
  done
  ok "Todos os containers foram parados."
}

# Logs
do_logs() {
  local service="${1:-}"
  if [[ -n "$service" ]]; then
    docker logs -f "openclaw-$service" 2>/dev/null || docker logs -f "openclaw" 2>/dev/null || {
      error "Serviço não encontrado. Tente sem argumento para ver todos."
      exit 1
    }
  else
    info "Logs de todos os serviços OpenClaw..."
    docker ps --filter "name=openclaw" --format "{{.Names}}" | while read -r name; do
      echo -e "\n${YELLOW}--- $name ---${NC}"
      docker logs --tail 20 "$name" 2>/dev/null || true
    done
  fi
}

# Main
case "$MODE" in
  simple|s)
    run_simple "$@"
    ;;
  full|f)
    run_full "$@"
    ;;
  dev|d)
    run_dev "$@"
    ;;
  prod|p)
    run_prod "$@"
    ;;
  sandbox|sb)
    run_sandbox "$@"
    ;;
  stop|down)
    do_stop
    ;;
  logs|log|l)
    do_logs "$@"
    ;;
  build|b)
    do_build
    ;;
  status|ps)
    show_status
    ;;
  help|--help|-h)
    cat <<'HELP'
OpenClaw Docker Start — Script simplificado de inicialização

Uso: ./docker-start.sh [modo] [opções]

Modos:
  simple    Inicia apenas o gateway (padrão). Ideal para testes rápidos.
  full      Inicia gateway + CLI (docker-compose.yml original).
  dev       Inicia em modo desenvolvimento com hot-reload.
  prod      Inicia com hardening de produção.
  sandbox   Inicia com sandbox habilitado.
  stop      Para todos os containers OpenClaw.
  logs      Mostra logs em tempo real.
  build     Rebuilda a imagem local.
  status    Mostra status dos containers.

Variáveis de ambiente:
  OPENCLAW_GATEWAY_TOKEN     Token de autenticação do gateway
  OPENCLAW_CONFIG_DIR        Diretório de configuração (padrão: ~/.openclaw)
  OPENCLAW_WORKSPACE_DIR     Diretório de workspace (padrão: ~/.openclaw/workspace)
  OPENCLAW_GATEWAY_PORT      Porta do gateway (padrão: 18789)
  OPENCLAW_IMAGE             Imagem Docker a usar (padrão: openclaw:local)

Exemplos:
  ./docker-start.sh simple
  ./docker-start.sh full --build
  OPENCLAW_SANDBOX=1 ./docker-start.sh full
  ./docker-start.sh dev
  ./docker-start.sh stop
  ./docker-start.sh logs
HELP
    ;;
  *)
    error "Modo desconhecido: $MODE"
    echo "Rode './docker-start.sh help' para ver os modos disponíveis."
    exit 1
    ;;
esac
