---
license: mit
language:
- en
tags:
- ethical-hacking
- penetration-testing
- cybersecurity
- json
- instruction-tuning
pretty_name: Thousands-Eye Ethical Hacking Dataset
size_categories:
- n<1K
task_categories:
- text-generation
---

# thousands-eye-dataset

Training data for **Thousands-Eye** — a Gemma 4 E2B LoRA fine-tune for ethical hacking and penetration testing.

| Split | Examples |
|---|---|
| train | 83 |
| valid | 15 |

## Format

Each record uses the Gemma 4 chat template with a structured JSON response:

```jsonl
{"text": "<bos><start_of_turn>user\n[EthHack-Agent] SCENARIO<end_of_turn>\n<start_of_turn>model\n{\"action\":\"...\",\"requires_authorization\":true,...}<end_of_turn>"}
```

Every response is a JSON object:

```json
{
  "action": "string",
  "target": "string",
  "requires_authorization": true,
  "techniques": ["..."],
  "tools": ["..."],
  "commands": ["..."],
  "steps": ["..."],
  "notes": "string"
}
```

## Attack Surfaces

Web, REST/GraphQL API, Active Directory, ADFS, Authentication, OAuth2/OIDC, SAML, Kubernetes, LLM/AI APIs, A2A Agents, WAF bypass, Kali orchestration.

## Ethics

All examples enforce `"requires_authorization": true`. This dataset is intended exclusively for authorized security research and red-team tooling.

## Model

Fine-tuned model: [`htunn/thousands-eye-gguf`](https://huggingface.co/htunn/thousands-eye-gguf) (GGUF) · [`htunn/thousands-eye-hf`](https://huggingface.co/htunn/thousands-eye-hf) (safetensors)
