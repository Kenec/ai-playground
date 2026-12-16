# LiteLLM

[LiteLLM](https://docs.litellm.ai/) proxy: one OpenAI-compatible endpoint in front of many LLM providers, with virtual keys, spend tracking and an admin UI.

| File | Purpose |
| --- | --- |
| `docker-compose.yml` | LiteLLM proxy + Postgres |
| `config.yaml` | Models and proxy settings |

## Use it

From the repo root:

```bash
make env            # first time only, then add your API keys to .env
make litellm-up
make litellm-health
make litellm-models
make litellm-chat MODEL=claude-sonnet PROMPT="What is LiteLLM?"
```

- API: `http://localhost:4000` (OpenAI-compatible, auth with `LITELLM_MASTER_KEY`)
- UI: `http://localhost:4000/ui` (log in with `UI_USERNAME` / `UI_PASSWORD`)

## Add a model

Add an entry under `model_list` in `config.yaml`, then `make litellm-restart`.

## Call it from code

Any OpenAI SDK works — point it at the proxy:

```python
from openai import OpenAI

client = OpenAI(base_url="http://localhost:4000", api_key="sk-change-me")
resp = client.chat.completions.create(
    model="claude-sonnet",
    messages=[{"role": "user", "content": "Hello!"}],
)
print(resp.choices[0].message.content)
```
