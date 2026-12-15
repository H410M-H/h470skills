---
name: litellm-bedrock
description: >-
  Run and use the LiteLLM proxy as an OpenAI-compatible gateway to Amazon Bedrock models.
  Config at ~/open-webui/litellm-config.yaml. Use when you need to access Qwen, Claude,
  DeepSeek or other Bedrock models via any OpenAI-compatible client or SDK.
---

# LiteLLM Bedrock Proxy

An OpenAI-compatible API gateway running locally on port 4000, routing to Amazon Bedrock models in ap-southeast-2.

## Start the Proxy

```bash
~/open-webui/start-nodocker.sh
```

Loads AWS credentials from `--profile admin`, starts LiteLLM on `http://localhost:4000`.

**To stop**: `Ctrl+C` in the terminal running it, or `pkill -f litellm`.

## Connection Details

| Setting | Value |
|---|---|
| Base URL | `http://localhost:4000` |
| API Key | `syncbay-local` |
| Protocol | OpenAI-compatible (Chat Completions API) |

## Available Models

| Model Name (use in API calls) | Bedrock Model ID | Category |
|---|---|---|
| `qwen3-coder-next` | `qwen.qwen3-coder-next` | Code generation |
| `qwen3-vl-235b` | `qwen.qwen3-vl-235b-a22b` | Vision + language |
| `claude-opus-4-6` | `au.anthropic.claude-opus-4-6-v1` | Flagship reasoning |
| `claude-sonnet-4-6` | `au.anthropic.claude-sonnet-4-6` | Balanced |
| `claude-haiku-4-5` | `au.anthropic.claude-haiku-4-5-20251001-v1:0` | Fast/cheap |
| `deepseek-v3` | `deepseek.v3-v1:0` | General reasoning |
| `mistral-large-3` | `mistral.mistral-large-3-675b-instruct` | General |

## Usage Examples

### curl
```bash
curl http://localhost:4000/v1/chat/completions \
  -H "Authorization: Bearer syncbay-local" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "qwen3-coder-next",
    "messages": [{"role": "user", "content": "Write a Python hello world"}],
    "max_tokens": 200
  }'
```

### Python — OpenAI SDK
```python
from openai import OpenAI

client = OpenAI(base_url="http://localhost:4000", api_key="syncbay-local")
response = client.chat.completions.create(
    model="qwen3-coder-next",
    messages=[{"role": "user", "content": "Write a Python hello world"}]
)
print(response.choices[0].message.content)
```

### Python — LiteLLM direct
```python
import litellm

response = litellm.completion(
    model="bedrock/qwen.qwen3-coder-next",
    messages=[{"role": "user", "content": "Hello"}],
    aws_region_name="ap-southeast-2"
)
print(response.choices[0].message.content)
```

### List Available Models
```bash
curl http://localhost:4000/models \
  -H "Authorization: Bearer syncbay-local"
```

## Configuration File

`~/open-webui/litellm-config.yaml` — edit this to add/change models:

```yaml
model_list:
  - model_name: qwen3-coder-next        # name used in API calls
    litellm_params:
      model: bedrock/qwen.qwen3-coder-next
      aws_region_name: ap-southeast-2

  - model_name: my-new-model
    litellm_params:
      model: bedrock/BEDROCK_MODEL_ID
      aws_region_name: ap-southeast-2

general_settings:
  master_key: syncbay-local             # API key for all requests
```

After editing the config, restart the proxy.

## Connect Other Tools

### VS Code Continue.dev
In `.continue/config.json`:
```json
{
  "models": [{
    "title": "Qwen Coder Next",
    "provider": "openai",
    "model": "qwen3-coder-next",
    "apiBase": "http://localhost:4000",
    "apiKey": "syncbay-local"
  }]
}
```

### Any OpenAI-compatible tool
- Base URL: `http://localhost:4000`
- API Key: `syncbay-local`
- Model: any name from the table above

## Troubleshooting

- **Port already in use**: `pkill -f litellm` then restart.
- **AccessDenied from Bedrock**: Check AWS credentials loaded correctly — verify with `aws sts get-caller-identity --profile admin`.
- **Model not found**: Check model name matches exactly what's in `litellm-config.yaml` (not the Bedrock model ID).
- **Slow cold start**: Qwen and other large models on Bedrock may take 5–10s for first token.
