# AI Playground — root Makefile
# Run `make help` to see all targets.

SHELL := /bin/bash
.DEFAULT_GOAL := help

ENV_FILE ?= .env
# Read a single value from .env (strips surrounding quotes). We deliberately do NOT
# `include` + `export` the whole file: Make keeps quotes literally, and exported vars
# would override Docker Compose's own (correct) .env parsing.
env_get = $(shell [ -f $(ENV_FILE) ] && sed -n 's/^$(1)=//p' $(ENV_FILE) | tail -1 | sed -e 's/^["'"'"']//' -e 's/["'"'"']$$//')

# All services share one Compose project so they can reach each other by name.
# To add a service: create infra/<name>/docker-compose.yml and append it here.
COMPOSE_FILES := infra/litellm/docker-compose.yml \
                 infra/ollama/docker-compose.yml
COMPOSE := docker compose --env-file $(ENV_FILE) $(addprefix -f ,$(COMPOSE_FILES))

LITELLM_PORT       := $(or $(call env_get,LITELLM_PORT),4000)
LITELLM_MASTER_KEY := $(call env_get,LITELLM_MASTER_KEY)
LITELLM_URL        := http://localhost:$(LITELLM_PORT)
MODEL              ?= claude-haiku
PROMPT             ?= Say hello from the AI playground in one sentence.

OLLAMA_MODEL ?= $(or $(call env_get,OLLAMA_MODEL),llama3.2)

.PHONY: help env check-env up down restart logs ps pull clean \
        litellm-up litellm-down litellm-restart litellm-logs \
        litellm-health litellm-models litellm-chat litellm-ui \
        ollama-up ollama-down ollama-logs ollama-pull ollama-list ollama-rm ollama-run

##@ General
help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage: make \033[36m<target>\033[0m\n"} \
		/^[a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2 } \
		/^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) }' $(MAKEFILE_LIST)

env: ## Create .env from .env.example (won't overwrite an existing .env)
	@if [ -f $(ENV_FILE) ]; then echo "$(ENV_FILE) already exists — leaving it alone."; \
	else cp .env.example $(ENV_FILE) && echo "Created $(ENV_FILE). Fill in your API keys."; fi

check-env:
	@[ -f $(ENV_FILE) ] || { echo "Missing $(ENV_FILE). Run 'make env' first."; exit 1; }

##@ Whole stack
up: check-env ## Start all services
	$(COMPOSE) up -d
	@echo "LiteLLM: $(LITELLM_URL) (UI: $(LITELLM_URL)/ui) | Ollama: http://localhost:$(or $(call env_get,OLLAMA_PORT),11434)"

down: ## Stop all services (keeps data)
	$(COMPOSE) down

restart: check-env ## Recreate all services (picks up .env / config changes)
	$(COMPOSE) up -d --force-recreate

logs: ## Tail logs of all services
	$(COMPOSE) logs -f

ps: ## Show running containers
	$(COMPOSE) ps

pull: ## Pull latest images
	$(COMPOSE) pull

clean: ## DESTROY everything: containers + volumes (DB, downloaded models)
	$(COMPOSE) down -v

##@ LiteLLM
litellm-up: check-env ## Start LiteLLM proxy + Postgres only
	$(COMPOSE) up -d litellm postgres

litellm-down: ## Stop LiteLLM proxy + Postgres
	$(COMPOSE) stop litellm postgres

litellm-restart: check-env ## Recreate LiteLLM (picks up .env and config.yaml changes)
	$(COMPOSE) up -d --force-recreate litellm

litellm-logs: ## Tail LiteLLM logs
	$(COMPOSE) logs -f litellm

litellm-health: ## Check the proxy is up
	@curl -fsS $(LITELLM_URL)/health/liveliness && echo

litellm-models: ## List models exposed by the proxy
	@curl -fsS $(LITELLM_URL)/v1/models -H "Authorization: Bearer $(LITELLM_MASTER_KEY)" \
		| python3 -c 'import sys, json; [print(m["id"]) for m in json.load(sys.stdin)["data"]]'

litellm-chat: ## Send a test prompt (MODEL=local PROMPT="...")
	@curl -sS $(LITELLM_URL)/v1/chat/completions \
		-H "Authorization: Bearer $(LITELLM_MASTER_KEY)" \
		-H "Content-Type: application/json" \
		-d '{"model": "$(MODEL)", "messages": [{"role": "user", "content": "$(PROMPT)"}]}' \
		| python3 -c 'import sys, json; r = json.load(sys.stdin); e = r.get("error"); print(r["choices"][0]["message"]["content"]) if not e else sys.exit("Error: " + str(e.get("message", e)))'

litellm-ui: ## Open the LiteLLM Admin UI
	@open $(LITELLM_URL)/ui 2>/dev/null || echo "Open $(LITELLM_URL)/ui"

##@ Ollama
ollama-up: check-env ## Start Ollama only
	$(COMPOSE) up -d ollama

ollama-down: ## Stop Ollama
	$(COMPOSE) stop ollama

ollama-logs: ## Tail Ollama logs
	$(COMPOSE) logs -f ollama

ollama-pull: ## Download a model (OLLAMA_MODEL=llama3.2)
	$(COMPOSE) exec ollama ollama pull $(OLLAMA_MODEL)

ollama-list: ## List downloaded models
	@$(COMPOSE) exec ollama ollama list

ollama-rm: ## Delete a downloaded model (OLLAMA_MODEL=...)
	$(COMPOSE) exec ollama ollama rm $(OLLAMA_MODEL)

ollama-run: ## Chat with a model directly in the terminal (OLLAMA_MODEL=...)
	$(COMPOSE) exec -it ollama ollama run $(OLLAMA_MODEL)
