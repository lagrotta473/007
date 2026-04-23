# OpenClaw — Makefile com targets Docker e build
# Uso: make [target]

.PHONY: build docker-build docker-simple docker-full docker-dev docker-prod docker-stop docker-logs docker-status docker-clean help

# =============================================================================
# Build Local
# =============================================================================

build:
	pnpm build

# =============================================================================
# Docker — Targets simplificados
# =============================================================================

## Build da imagem Docker local
docker-build:
	DOCKER_BUILDKIT=1 docker build \
		--build-arg "OPENCLAW_EXTENSIONS=$(OPENCLAW_EXTENSIONS)" \
		--build-arg "OPENCLAW_INSTALL_DOCKER_CLI=$(OPENCLAW_INSTALL_DOCKER_CLI)" \
		-t "openclaw:local" \
		-f Dockerfile .

## Inicia o gateway no modo simples (apenas gateway)
docker-simple:
	./docker-start.sh simple

## Inicia gateway + CLI (docker-compose.yml original)
docker-full:
	./docker-start.sh full

## Inicia em modo desenvolvimento com hot-reload
docker-dev:
	./docker-start.sh dev

## Inicia com hardening de produção
docker-prod:
	./docker-start.sh prod

## Inicia com sandbox habilitado
docker-sandbox:
	OPENCLAW_SANDBOX=1 ./docker-start.sh full

## Para todos os containers OpenClaw
docker-stop:
	./docker-start.sh stop

## Mostra logs em tempo real
docker-logs:
	./docker-start.sh logs

## Mostra status dos containers
docker-status:
	./docker-start.sh status

## Limpa containers, volumes e imagens órfãs do OpenClaw
docker-clean:
	@echo "Limpando containers e volumes do OpenClaw..."
	-docker compose -f docker-compose.yml down -v 2>/dev/null || true
	-docker compose -f docker-compose.simple.yml down -v 2>/dev/null || true
	-docker compose -f docker-compose.dev.yml down -v 2>/dev/null || true
	-docker rm -f openclaw openclaw-gateway openclaw-cli openclaw-dev 2>/dev/null || true
	-docker volume rm openclaw-dev-node_modules openclaw-dev-pnpm-store 2>/dev/null || true
	-docker image prune -f --filter "label=org.opencontainers.image.title=OpenClaw" 2>/dev/null || true
	@echo "Limpeza concluída."

# =============================================================================
# Help
# =============================================================================

help:
	@echo "OpenClaw — Targets disponíveis"
	@echo ""
	@echo "Build:"
	@echo "  make build          Build local do projeto (pnpm build)"
	@echo ""
	@echo "Docker:"
	@echo "  make docker-build   Build da imagem Docker local"
	@echo "  make docker-simple  Inicia apenas o gateway (rápido)"
	@echo "  make docker-full    Inicia gateway + CLI"
	@echo "  make docker-dev     Inicia em modo desenvolvimento"
	@echo "  make docker-prod    Inicia com hardening de produção"
	@echo "  make docker-sandbox Inicia com sandbox habilitado"
	@echo "  make docker-stop    Para todos os containers"
	@echo "  make docker-logs    Mostra logs em tempo real"
	@echo "  make docker-status  Mostra status dos containers"
	@echo "  make docker-clean   Limpa containers, volumes e imagens"
	@echo ""
	@echo "Ajuda:"
	@echo "  make help           Mostra esta mensagem"
	@echo ""
	@echo "Variáveis:"
	@echo "  OPENCLAW_GATEWAY_TOKEN      Token de autenticação"
	@echo "  OPENCLAW_EXTENSIONS         Extensões a instalar no build"
	@echo "  OPENCLAW_INSTALL_DOCKER_CLI Instalar Docker CLI (1 para sandbox)"
