# AI Playground

A sandbox for trying out AI concepts end to end.

## Layout

```
.
├── Makefile          # every command starts here — run `make help`
├── .env.example      # template for secrets/config (copy to .env)
└── infra/            # shared services the experiments run against
    ├── litellm/      # LLM gateway (OpenAI-compatible proxy over many providers)
    └── ollama/       # local open-weight models (free, offline)
```

As the playground grows, experiments can live in their own top-level folders (e.g. `experiments/rag/`, `experiments/agents/`) and talk to the services in `infra/`.

## Quick start

Requires Docker with Compose v2.

```bash
make env          # creates .env — add your ANTHROPIC_API_KEY / OPENAI_API_KEY
make up           # starts LiteLLM + Postgres + Ollama
make ollama-pull  # downloads the default local model (llama3.2)
make litellm-chat MODEL=local          # free local model via the proxy
make litellm-chat MODEL=claude-sonnet  # needs Anthropic API credits
```

`make clean` destroys everything (containers, database, downloaded models).

Testing virtual keys (per-app API keys with budgets and rate limits) is covered in
[infra/litellm/README.md](infra/litellm/README.md#virtual-keys).

See [infra/litellm/README.md](infra/litellm/README.md) and [infra/ollama/README.md](infra/ollama/README.md) for details.
