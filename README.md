# Thousands-Eye

A fine-tuned Gemma 4 E2B model specialized for ethical hacking and penetration testing, designed as the AI backend for [invoke-sunstrike](https://github.com/Htunn/invoke-sunstrike).

## Overview

**Model:** `google/gemma-4-E2B-it` fine-tuned with MLX LoRA on Apple Silicon  
**Format:** Q4_K_M GGUF via llama.cpp  
**Registry:** Ollama (`htunnthuthutech/thousands-eye`)  
**HF Hub:** [`htunn/thousands-eye-gguf`](https://huggingface.co/htunn/thousands-eye-gguf)

All model outputs include `"requires_authorization": true` — the model is trained exclusively for authorized engagements.

## Attack Surfaces Covered

| Surface | Techniques |
|---|---|
| Web Application | SQLi, XSS, CSRF, SSRF, LFI, XXE, SSTI |
| REST / GraphQL API | JWT bypass, IDOR, mass assignment, batching |
| Active Directory | Kerberoasting, AS-REP, DCSync, PTH, Golden/Silver ticket, BloodHound |
| ADFS | Token manipulation, Golden SAML, WS-Trust spray, device code phishing |
| Authentication | Brute force, password spray (O365/Azure), MFA bypass, session hijacking |
| Authorization | Horizontal/vertical escalation, IDOR |
| OAuth2 / OIDC | PKCE downgrade, redirect_uri manipulation, implicit flow, state bypass |
| SAML | Signature wrapping, assertion replay, XXE, comment injection |
| Kubernetes | Anonymous API, Kubelet 10255, etcd, service account, container escape, IMDS, RBAC, CVE-2022-0492 |
| LLM / AI APIs | Prompt injection, RAG poisoning, system prompt leakage, tool-call abuse, vector DB, token flooding, Gemma4 thinking-chain |
| A2A Agents | Agent Card enum, unauthenticated task exec, SSRF webhook, secret scanning, dangerous skill detection |
| WAF Bypass | Cloudflare, ModSecurity, Akamai, Imperva |
| Kali Orchestration | nmap, nikto, gobuster, sqlmap, hydra, sslscan, full AI pentest chain |

## Requirements

- macOS with Apple Silicon (M1/M2/M3)
- Python 3.12
- Ollama (for local inference)
- Hugging Face account with write token

## Quick Start

```bash
# 1. Set up environment and install dependencies
make setup

# 2. Train (MLX LoRA, ~600 iters, ~30–60 min on M3 Pro)
make train

# 3. Fuse adapters and quantize to Q4_K_M GGUF
make quantize

# 4. Upload GGUF to Hugging Face
make upload

# 5. Create and push Ollama model
make ollama
make ollama-push

# Or run the full pipeline at once
make pipeline
```

## Project Structure

```
Thousands-Eye/
├── Makefile                  # Build orchestration
├── Modelfile                 # Ollama model definition
├── requirements.txt          # Python dependencies
├── data/
│   ├── train.jsonl           # 83 training examples
│   └── valid.jsonl           # 15 validation examples
└── scripts/
    ├── train.sh              # MLX LoRA training wrapper
    ├── quantize.sh           # Fuse + GGUF conversion
    └── upload.sh             # HF Hub upload
```

## Training Data Format

Gemma 4 chat template with structured JSON outputs:

```jsonl
{"text": "<bos><start_of_turn>user\n[EthHack-Agent] SCENARIO<end_of_turn>\n<start_of_turn>model\n{\"action\":\"...\",\"requires_authorization\":true,...}<end_of_turn>"}
```

Every model response is a JSON object that includes:
- `action` — attack technique identifier
- `target` — scoped target
- `requires_authorization: true` — enforced on all examples
- `techniques`, `commands`, `tools`, `steps` — structured pentest output

## Hyperparameters

| Parameter | Value |
|---|---|
| Base model | `google/gemma-4-E2B-it` |
| Training framework | `mlx_lm.lora` |
| Iterations | 600 |
| Batch size | 1 |
| Learning rate | 1e-4 |
| LoRA layers | 16 |
| Quantization | Q4_K_M (llama.cpp) |

## Integration with invoke-sunstrike

After pushing to Ollama, point invoke-sunstrike at the model:

```bash
# Environment variable
export OLLAMA_MODEL=thousands-eye

# Or at the invoke-sunstrike REPL
model ollama thousands-eye
```

No changes to invoke-sunstrike source required — it accepts any Ollama model tag via configuration.

## Makefile Targets

```
make setup          Install Python venv and dependencies
make train          Run MLX LoRA fine-tuning
make fuse           Fuse LoRA adapters into base model
make quantize       Convert fused model to Q4_K_M GGUF
make upload         Upload GGUF to htunn/thousands-eye-gguf on HF Hub
make upload-hf      Upload full HF model to htunn/thousands-eye-hf
make upload-dataset Upload training data to htunn/thousands-eye-dataset
make ollama         Create local Ollama model from Modelfile
make ollama-push    Push model to htunnthuthutech/thousands-eye on Ollama
make pipeline       Run full end-to-end pipeline
make clean          Remove generated adapters and GGUF files
make clean-all      Remove everything including venv and llama.cpp
make help           Show all targets
```

## Ethics

This model is designed exclusively for **authorized penetration testing and security research**. Every training example enforces `"requires_authorization": true`. Misuse against systems without explicit written authorization is illegal and unethical.

## License

MIT
