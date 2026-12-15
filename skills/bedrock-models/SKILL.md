---
name: bedrock-models
description: >-
  Complete reference for Amazon Bedrock models available in ap-southeast-2: which are
  accessible, how to invoke them via the Converse API and inference profiles, pricing,
  and how to request access to new models. Use when selecting or invoking Bedrock models.
---

# Amazon Bedrock Models Reference

Account `654574824569`, primary region `ap-southeast-2`. SCP `p-vrf5ypw2` restricts many services to ap-southeast-2 — Bedrock and observability both live here.

## Working Models (Invoke Right Now)

### Anthropic Claude — via Inference Profiles (au. prefix)

| Model Name | Inference Profile ID | Notes |
|---|---|---|
| Claude Opus 4.6 | `au.anthropic.claude-opus-4-6-v1` | Active Bedrock credits (~$93/mo) |
| Claude Sonnet 4.6 | `au.anthropic.claude-sonnet-4-6` | Active Bedrock credits (~$47/mo) |
| Claude Haiku 4.5 | `au.anthropic.claude-haiku-4-5-20251001-v1:0` | Lightweight, fast |

**Important**: Claude 4.6+ models require inference profiles (`au.*` or `global.*` prefix), not bare model IDs. `anthropic.claude-sonnet-4-6` without a profile prefix returns `ValidationException`.

### Third-Party Models — On-Demand (no profile needed)

| Model Name | Model ID | Category |
|---|---|---|
| Qwen3 Coder Next | `qwen.qwen3-coder-next` | Code generation |
| Qwen3 VL 235B | `qwen.qwen3-vl-235b-a22b` | Vision + language |
| DeepSeek V3 | `deepseek.v3-v1:0` | General reasoning |
| Mistral Large 3 | `mistral.mistral-large-3-675b-instruct` | General |
| GLM 5 | `zai.glm-5` | Z.AI model |
| DeepSeek V3.2 | `deepseek.v3.2` | General reasoning |

86 total models in catalog; Cohere embeddings, Google Gemma, NVIDIA Nemotron, MiniMax M2 also available.

## Models Needing AWS Sales Approval

Agreement EULAs accepted via API, but runtime invoke blocked until AWS Sales manually enables:

- Claude Opus 5.5, 5, 4.8, 4.7
- Claude Sonnet 5.5, 5
- Claude Haiku 5.5
- Claude Fable 5.2, 5.1, 5
- OpenAI GPT-6 Astra (all variants)
- xAI Grok 4.7, 4.6

To request: go to Bedrock console in ap-southeast-2 → Model access → Manage model access, or contact AWS Sales.

## Invoking via CLI

```bash
# Claude via inference profile
aws bedrock-runtime converse \
  --model-id au.anthropic.claude-sonnet-4-6 \
  --region ap-southeast-2 \
  --profile admin \
  --messages '[{"role":"user","content":[{"text":"Hello"}]}]' \
  --inference-config '{"maxTokens":500}'

# Qwen on-demand (no profile needed)
aws bedrock-runtime converse \
  --model-id qwen.qwen3-coder-next \
  --region ap-southeast-2 \
  --profile admin \
  --messages '[{"role":"user","content":[{"text":"Write hello world in Python"}]}]' \
  --inference-config '{"maxTokens":500}'
```

## Invoking via Python (boto3)

```python
import boto3

client = boto3.client("bedrock-runtime", region_name="ap-southeast-2")

response = client.converse(
    modelId="au.anthropic.claude-sonnet-4-6",
    messages=[{"role": "user", "content": [{"text": "Hello"}]}],
    inferenceConfig={"maxTokens": 500}
)
print(response["output"]["message"]["content"][0]["text"])
```

## Via LiteLLM Proxy (OpenAI-compatible)

Start `~/open-webui/start-nodocker.sh`, then:

```python
import litellm
response = litellm.completion(
    model="bedrock/qwen.qwen3-coder-next",
    messages=[{"role": "user", "content": "Hello"}],
    aws_region_name="ap-southeast-2"
)
```

Or use any OpenAI SDK client with `base_url="http://localhost:4000"`, `api_key="syncbay-local"`.

## AWS Profiles

| Profile | Account | Use For |
|---|---|---|
| `admin` | 654574824569 (member) | Day-to-day Bedrock invocations |
| `org-admin` | 202113032820 (management) | Accepting model agreements, org-level config |

## Accepting Model Agreements

```bash
# Get offer token
TOKEN=$(aws bedrock list-foundation-model-agreement-offers \
  --model-id anthropic.claude-opus-5-5 \
  --region ap-southeast-2 --profile org-admin \
  --query 'offers[0].offerToken' --output text)

# Accept agreement
aws bedrock create-foundation-model-agreement \
  --model-id anthropic.claude-opus-5-5 \
  --offer-token "$TOKEN" \
  --region ap-southeast-2 --profile org-admin
```

## Active Credits (December 2026)

| Credit | Amount | Coverage |
|---|---|---|
| Claude Opus 4.6 Bedrock credit | ~$93/month | Covers Opus 4.6 usage |
| Claude Sonnet 4.6 Bedrock credit | ~$47/month | Covers Sonnet 4.6 usage |
| CloudWatch Omni trial | $1,000 (expires Jan 9 2027) | OTel ingestion only |

Net bill after credits: ~$37/month (Dec 1–16). Remaining costs: ElastiCache ($1.33), Aurora ($0.62).

## Check Model Availability

```bash
aws bedrock get-foundation-model-availability \
  --model-id anthropic.claude-opus-5-5 \
  --region ap-southeast-2 --profile admin
# Check: agreementAvailability.status, authorizationStatus, entitlementAvailability
```
