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

## Virtual keys

A virtual key is a LiteLLM-issued API key (`sk-...`) you hand to an app, experiment or person instead of your real
provider keys. Each key can be limited to certain **models**, a **budget** (USD), a **rate limit** and an **expiry**,
and LiteLLM tracks its **spend**. Revoke it any time without touching your provider keys.

Keys are stored in Postgres and managed with the **master key** (`LITELLM_MASTER_KEY` in `.env`).

### Setup

Make sure the stack is running (`make up`), then load the master key into your shell:

```bash
export LITELLM_MASTER_KEY=$(grep '^LITELLM_MASTER_KEY=' .env | cut -d= -f2- | tr -d '"')
```

### 1. Create a key

**From the UI:** `make litellm-ui` → log in (`UI_USERNAME` / `UI_PASSWORD`) → **Virtual Keys** → **+ Create New Key**.

**From the API:**

```bash
curl -s http://localhost:4000/key/generate \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "key_alias": "demo",
    "models": ["local"],
    "max_budget": 1,
    "rpm_limit": 2,
    "duration": "1h"
  }'
```

The response contains `"key": "sk-..."`. Save it, because it is shown only once:

```bash
export VIRTUAL_KEY=sk-...   # paste the key from the response
```

Every field is optional; leave one out to remove that limit.

| Field | Example | Meaning |
| --- | --- | --- |
| `key_alias` | `"demo"` | Readable name (must be unique) |
| `models` | `["local", "claude-haiku"]` | Models the key may call (omit = all) |
| `max_budget` | `5` | Max spend in USD; requests are blocked once reached |
| `rpm_limit` / `tpm_limit` | `10` / `10000` | Requests / tokens per minute |
| `duration` | `"30m"`, `"1h"`, `"7d"` | Time until the key expires (omit = never) |
| `metadata` | `{"team": "rag"}` | Free-form tags, shown in spend reports |

### 2. Test it

**Allowed model** (succeeds):

```bash
curl -s http://localhost:4000/v1/chat/completions \
  -H "Authorization: Bearer $VIRTUAL_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model": "local", "messages": [{"role": "user", "content": "Say hi in 3 words"}]}'
```

**Model not on the key** (fails with `key_model_access_denied`):

```bash
curl -s http://localhost:4000/v1/chat/completions \
  -H "Authorization: Bearer $VIRTUAL_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model": "claude-haiku", "messages": [{"role": "user", "content": "hi"}]}'
```

**Rate limit:** run the allowed request 3 times within a minute. The 3rd returns `429 Rate limit exceeded`.

**Budget:** Ollama models cost $0, so to see a budget block requests, create a key for a paid model
(e.g. `"models": ["claude-haiku"]`) with `"max_budget": 0.0001` and send a couple of requests.

**From code:** a virtual key works anywhere an OpenAI key does:

```python
from openai import OpenAI

client = OpenAI(base_url="http://localhost:4000", api_key="sk-...")  # your virtual key
```

### 3. Manage keys

```bash
# Spend and limits for one key
curl -s "http://localhost:4000/key/info?key=$VIRTUAL_KEY" \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY"

# List all keys
curl -s "http://localhost:4000/key/list?return_full_object=true" \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY"

# Change limits on an existing key
curl -s http://localhost:4000/key/update \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d "{\"key\": \"$VIRTUAL_KEY\", \"models\": [\"local\", \"claude-haiku\"], \"rpm_limit\": 10}"

# Delete (revoke) a key, which stops working immediately (401)
curl -s http://localhost:4000/key/delete \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d "{\"keys\": [\"$VIRTUAL_KEY\"]}"
```

Tip: pipe any of these into `| python3 -m json.tool` for readable output.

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
