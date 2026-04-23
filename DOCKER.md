# OpenClaw — Docker Setup Completo

Este diretório contém múltiplas configurações Docker para diferentes cenários de uso do OpenClaw.

## 📁 Arquivos Docker

| Arquivo | Propósito |
|---------|-----------|
| `Dockerfile` | Imagem principal (multi-stage, produção) |
| `Dockerfile.sandbox` | Imagem base para sandbox de agentes |
| `Dockerfile.sandbox-browser` | Sandbox com Chromium + VNC + noVNC |
| `Dockerfile.sandbox-common` | Base comum para sandboxes (Bun, Homebrew, etc.) |
| `docker-compose.yml` | Gateway + CLI (configuração original completa) |
| `docker-compose.simple.yml` | **Novo** — Apenas gateway, ideal para deploys rápidos |
| `docker-compose.dev.yml` | **Novo** — Desenvolvimento com hot-reload |
| `docker-compose.prod.yml` | **Novo** — Overlay de hardening para produção |
| `docker-start.sh` | **Novo** — Script unificado de inicialização |
| `.env.docker.example` | **Novo** — Template de variáveis de ambiente Docker |
| `.dockerignore` | Exclusões do build context |

## 🚀 Início Rápido

### Método 1: Script Simplificado (Recomendado)

```bash
# 1. Configure o ambiente
cp .env.docker.example .env
# Edite .env e preencha OPENCLAW_GATEWAY_TOKEN

# 2. Inicie
./docker-start.sh simple   # apenas gateway (rápido)
./docker-start.sh full     # gateway + CLI
./docker-start.sh dev      # modo desenvolvimento
./docker-start.sh prod     # produção com hardening
./docker-start.sh sandbox  # com sandbox habilitado

# 3. Pare
./docker-start.sh stop
```

### Método 2: Make Targets

```bash
make docker-build    # build da imagem
make docker-simple   # inicia gateway
make docker-full     # inicia gateway + CLI
make docker-dev      # inicia em modo dev
make docker-prod     # inicia com hardening
make docker-sandbox  # inicia com sandbox
make docker-stop     # para tudo
make docker-logs     # logs em tempo real
make docker-clean    # limpa containers/volumes
make help            # ajuda completa
```

### Método 3: Docker Compose Direto

```bash
# Simples (apenas gateway)
docker compose -f docker-compose.simple.yml up -d

# Desenvolvimento
docker compose -f docker-compose.dev.yml up -d

# Produção (overlay)
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d

# Sandbox
OPENCLAW_SANDBOX=1 docker compose -f docker-compose.yml up -d
```

## 🔧 Modos Disponíveis

### `simple` — Deploy Rápido
- Apenas o serviço gateway
- Ideal para VPS, homelab, primeiros testes
- Mínimo de recursos e complexidade

```bash
./docker-start.sh simple
# Acesse: http://localhost:18789
```

### `full` — Gateway + CLI
- Gateway + container CLI separado
- CLI compartilha network namespace do gateway
- Ideal para uso completo com todas as ferramentas

```bash
./docker-start.sh full
# CLI: docker compose run --rm openclaw-cli [comando]
```

### `dev` — Desenvolvimento
- Código-fonte montado via volume (hot-reload)
- `node_modules` em volume nomeado (performance)
- Porta 5173 para UI dev server
- Requer `pnpm install` na primeira execução

```bash
./docker-start.sh dev
# ou para instalar dependências primeiro:
docker compose -f docker-compose.dev.yml run --rm openclaw-dev pnpm install
```

### `prod` — Produção
- Overlay do `docker-compose.yml` base
- Read-only root filesystem
- Resource limits (CPU/memória)
- Logging com rotação
- Capabilities mínimas
- Healthcheck mais frequente

```bash
./docker-start.sh prod
```

### `sandbox` — Isolamento de Agentes
- Habilita execução de agentes em containers isolados
- Monta Docker socket no gateway
- Requer `OPENCLAW_INSTALL_DOCKER_CLI=1`

```bash
OPENCLAW_SANDBOX=1 ./docker-start.sh full
# ou
./docker-start.sh sandbox
```

## 📋 Variáveis de Ambiente

Copie `.env.docker.example` para `.env` e ajuste:

| Variável | Padrão | Descrição |
|----------|--------|-----------|
| `OPENCLAW_GATEWAY_TOKEN` | *(gerado)* | Token de autenticação do gateway |
| `OPENCLAW_CONFIG_DIR` | `~/.openclaw` | Diretório de configuração |
| `OPENCLAW_WORKSPACE_DIR` | `~/.openclaw/workspace` | Diretório de workspace |
| `OPENCLAW_GATEWAY_PORT` | `18789` | Porta do gateway |
| `OPENCLAW_BRIDGE_PORT` | `18790` | Porta do bridge |
| `OPENCLAW_GATEWAY_BIND` | `lan` | Bind do gateway (lan/loopback) |
| `OPENCLAW_IMAGE` | `openclaw:local` | Imagem Docker a usar |
| `OPENCLAW_EXTENSIONS` | — | Extensões a pré-instalar |
| `OPENCLAW_DOCKER_APT_PACKAGES` | — | Pacotes apt extras |
| `OPENCLAW_SANDBOX` | — | Habilitar sandbox |
| `OPENCLAW_TZ` | `UTC` | Fuso horário |
| `N8N_WEBHOOK_URL` | — | URL do webhook n8n para automações |
| `OPEN_CLOUD_API_KEY` | — | Chave de API para serviços Open Cloud |

## 🔒 Segurança

### Token de Gateway
O token é **obrigatório** quando `bind=lan` (padrão em Docker). O script `docker-start.sh` gera automaticamente se não estiver definido, mas **salve-o** para reuso:

```bash
export OPENCLAW_GATEWAY_TOKEN=$(openssl rand -hex 32)
echo "OPENCLAW_GATEWAY_TOKEN=$OPENCLAW_GATEWAY_TOKEN" >> ~/.openclaw/.env
```

### Produção
Use o overlay `docker-compose.prod.yml` para:
- Read-only root filesystem
- tmpfs para `/tmp` e `/var/tmp`
- Drop de todas as capabilities exceto `NET_BIND_SERVICE`
- `no-new-privileges:true`
- Resource limits

### Sandbox
O sandbox isola a execução de ferramentas dos agentes em containers separados. Requer:
1. Docker socket acessível
2. Docker CLI instalado na imagem (`OPENCLAW_INSTALL_DOCKER_CLI=1`)
3. Grupo docker do host mapeado

## 🐛 Troubleshooting

### Permissões (`EACCES`)
```bash
sudo chown -R 1000:1000 ~/.openclaw ~/.openclaw/workspace
```

### OOM durante build
Aumente a memória do Docker para pelo menos **2GB** (recomendado 4GB).

### Porta em uso
```bash
# Verifique o que está usando a porta 18789
lsof -i :18789
# ou
ss -tlnp | grep 18789
```

### Reset de config
```bash
./docker-start.sh stop
make docker-clean
rm -rf ~/.openclaw
./docker-start.sh simple
```

## 📚 Referências

- [Documentação oficial Docker](docs/install/docker.md)
- [Sandboxing](docs/gateway/sandboxing.md)
- [Segurança](docs/gateway/security.md)
- [Configuração](docs/gateway/configuration.md)
