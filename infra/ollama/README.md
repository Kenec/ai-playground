# Ollama

[Ollama](https://ollama.com/) runs open-weight models (Llama, Qwen, Gemma, Mistral, …) locally. It's free, offline and private.
LiteLLM routes to it, so you call local models through the same endpoint as everything else.

## Use it

From the repo root:

```bash
make up                                   # starts Ollama together with LiteLLM
make ollama-pull                          # pulls the default model (OLLAMA_MODEL in .env)
make ollama-pull OLLAMA_MODEL=qwen2.5:7b  # or any model from https://ollama.com/library
make ollama-list                          # models on disk
make litellm-chat MODEL=local             # chat via LiteLLM using OLLAMA_MODEL
make litellm-chat MODEL=ollama/qwen2.5:7b # chat with any pulled model
```

## Performance on macOS

Docker on macOS can't use the GPU, so models run on the CPU, and Docker's memory limit
(Docker Desktop → Settings → Resources) caps how large a model can be. Small models such as `llama3.2` (3B) or `qwen2.5:3b`
work well. For bigger models, run Ollama natively:

```bash
brew install ollama && ollama serve
# in .env:
OLLAMA_API_BASE=http://host.docker.internal:11434
make restart
```
