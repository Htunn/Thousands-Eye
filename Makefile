PYTHON      := python3.12
VENV        := thousands-eye-env
VENV_BIN    := $(VENV)/bin
PIP         := $(VENV_BIN)/pip
ACTIVATE    := source $(VENV_BIN)/activate

MODEL        := google/gemma-4-E2B-it
DATA_DIR     := ./data
ADAPTER_PATH := ./thousands_eye_adapters
HF_OUTPUT    := ./thousands-eye-hf
F16_GGUF     := ./thousands-eye-f16.gguf
Q4_GGUF      := ./thousands-eye-Q4_K_M.gguf
LLAMA_CPP    := ./llama.cpp

HF_USERNAME    := htunn
OLLAMA_USERNAME := htunnthuthutech
OLLAMA_REPO    := thousands-eye
REPO_NAME      := thousands-eye-gguf
REPO_NAME_HF   := thousands-eye-hf
DATASET_REPO   := thousands-eye-dataset

ITERS         := 600
BATCH_SIZE    := 1
LEARNING_RATE := 1e-4
LORA_LAYERS   := 16

.PHONY: all setup install train fuse quantize upload upload-hf upload-dataset ollama ollama-push pipeline clean clean-all help

all: help

## Create Python venv and install dependencies
setup:
	@echo "Creating Python 3.12 virtual environment..."
	$(PYTHON) -m venv $(VENV)
	$(PIP) install --upgrade pip
	$(PIP) install -U "mlx-lm[train]>=0.18.0" \
		"huggingface_hub>=0.24.0" \
		"transformers>=4.44.0" \
		"safetensors>=0.4.0" \
		"numpy>=1.24.0" \
		"datasets>=2.20.0" \
		"scikit-learn>=1.3.0"
	@echo "Setup complete. Activate with: source $(VENV)/bin/activate"

## Install dependencies into an existing venv
install:
	$(PIP) install -r requirements.txt

## Run MLX LoRA fine-tuning
train:
	@if [ ! -f "$(DATA_DIR)/train.jsonl" ]; then echo "ERROR: $(DATA_DIR)/train.jsonl not found"; exit 1; fi
	@if [ ! -f "$(DATA_DIR)/valid.jsonl" ]; then echo "ERROR: $(DATA_DIR)/valid.jsonl not found"; exit 1; fi
	@echo "Starting MLX LoRA fine-tuning for thousands-eye..."
	$(ACTIVATE) && mlx_lm.lora \
		--model "$(MODEL)" \
		--data "$(DATA_DIR)" \
		--train \
		--iters $(ITERS) \
		--batch-size $(BATCH_SIZE) \
		--learning-rate $(LEARNING_RATE) \
		--num-layers $(LORA_LAYERS) \
		--adapter-path "$(ADAPTER_PATH)"
	@echo "Fine-tuning complete. Adapters saved to: $(ADAPTER_PATH)"

## Fuse LoRA adapters into Hugging Face format
fuse:
	@if [ ! -d "$(ADAPTER_PATH)" ]; then echo "ERROR: $(ADAPTER_PATH) not found — run 'make train' first"; exit 1; fi
	@echo "Fusing adapters to HF format..."
	$(ACTIVATE) && mlx_lm.fuse \
		--model "$(MODEL)" \
		--adapter-path "$(ADAPTER_PATH)" \
		--save-path "$(HF_OUTPUT)"
	@echo "Fused model saved to: $(HF_OUTPUT)"

## Convert fused model to GGUF and quantize to Q4_K_M
quantize: fuse
	@if [ ! -d "$(LLAMA_CPP)" ]; then \
		echo "Cloning llama.cpp..."; \
		git clone https://github.com/ggml-org/llama.cpp "$(LLAMA_CPP)"; \
		$(PIP) install -r "$(LLAMA_CPP)/requirements.txt"; \
		$(PIP) install "transformers>=5.0.0" "numpy>=2.0.0" "scipy>=1.13.0"; \
	fi
	@echo "Converting to FP16 GGUF..."
	$(ACTIVATE) && python "$(LLAMA_CPP)/convert_hf_to_gguf.py" "$(HF_OUTPUT)" \
		--outfile "$(F16_GGUF)" \
		--outtype f16
	@if [ ! -f "$(LLAMA_CPP)/build/bin/llama-quantize" ]; then \
		echo "Building llama.cpp binaries..."; \
		cmake -B "$(LLAMA_CPP)/build" -S "$(LLAMA_CPP)" -DCMAKE_BUILD_TYPE=Release -DGGML_METAL=ON; \
		cmake --build "$(LLAMA_CPP)/build" --config Release -j$$(sysctl -n hw.logicalcpu) --target llama-quantize; \
	fi
	@echo "Quantizing to Q4_K_M..."
	"$(LLAMA_CPP)/build/bin/llama-quantize" "$(F16_GGUF)" "$(Q4_GGUF)" Q4_K_M
	@echo "Quantization complete: $(Q4_GGUF)"

## Upload Q4_K_M GGUF to Hugging Face Hub
upload:
	@if [ ! -f "$(Q4_GGUF)" ]; then echo "ERROR: $(Q4_GGUF) not found — run 'make quantize' first"; exit 1; fi
	$(ACTIVATE) && hf auth whoami || (echo "ERROR: Not logged in — run 'hf auth login'"; exit 1)
	@echo "Uploading $(Q4_GGUF) → $(HF_USERNAME)/$(REPO_NAME) ..."
	$(ACTIVATE) && PYTHONUNBUFFERED=1 TQDM_MININTERVAL=0.1 hf upload "$(HF_USERNAME)/$(REPO_NAME)" \
		"$(Q4_GGUF)" \
		thousands-eye-Q4_K_M.gguf \
		--commit-message "Upload Q4_K_M GGUF"
	$(ACTIVATE) && hf upload "$(HF_USERNAME)/$(REPO_NAME)" \
		README.md README.md \
		--commit-message "Add model card"
	@echo "✓ Uploaded to: https://huggingface.co/$(HF_USERNAME)/$(REPO_NAME)"

## Upload fused HF safetensors model to Hugging Face Hub (required for vLLM / Transformers)
upload-hf:
	@if [ ! -d "$(HF_OUTPUT)" ]; then echo "ERROR: $(HF_OUTPUT) not found — run 'make fuse' first"; exit 1; fi
	$(ACTIVATE) && hf auth whoami || (echo "ERROR: Not logged in — run 'hf auth login'"; exit 1)
	@echo "Uploading $(HF_OUTPUT)/ → $(HF_USERNAME)/$(REPO_NAME_HF) ..."
	$(ACTIVATE) && PYTHONUNBUFFERED=1 TQDM_MININTERVAL=0.1 hf upload "$(HF_USERNAME)/$(REPO_NAME_HF)" \
		"$(HF_OUTPUT)" \
		. \
		--repo-type model \
		--commit-message "Upload fused safetensors model"
	@echo "✓ Uploaded to: https://huggingface.co/$(HF_USERNAME)/$(REPO_NAME_HF)"

## Upload train/valid JSONL splits to the Hugging Face dataset repo
upload-dataset:
	@if [ ! -f "$(DATA_DIR)/train.jsonl" ]; then echo "ERROR: $(DATA_DIR)/train.jsonl not found"; exit 1; fi
	@if [ ! -f "$(DATA_DIR)/valid.jsonl" ]; then echo "ERROR: $(DATA_DIR)/valid.jsonl not found"; exit 1; fi
	$(ACTIVATE) && hf auth whoami || (echo "ERROR: Not logged in — run 'hf auth login'"; exit 1)
	@echo "Uploading $(DATA_DIR)/ → $(HF_USERNAME)/$(DATASET_REPO) ..."
	$(ACTIVATE) && PYTHONUNBUFFERED=1 TQDM_MININTERVAL=0.1 hf upload "$(HF_USERNAME)/$(DATASET_REPO)" \
		"$(DATA_DIR)" \
		. \
		--repo-type dataset \
		--commit-message "Upload training dataset"
	@echo "✓ Uploaded to: https://huggingface.co/datasets/$(HF_USERNAME)/$(DATASET_REPO)"

## Create and run the Ollama model from Modelfile
ollama:
	@which ollama > /dev/null || (echo "ERROR: ollama not found in PATH"; exit 1)
	ollama create thousands-eye -f Modelfile
	@echo "Model ready. Run with: ollama run thousands-eye"

## Copy local model and push to Ollama registry
ollama-push:
	@which ollama > /dev/null || (echo "ERROR: ollama not found in PATH"; exit 1)
	ollama cp thousands-eye $(OLLAMA_USERNAME)/$(OLLAMA_REPO)
	ollama push $(OLLAMA_USERNAME)/$(OLLAMA_REPO)
	@echo "Pushed to: https://ollama.com/$(OLLAMA_USERNAME)/$(OLLAMA_REPO)"

## Run the full pipeline: train -> quantize -> upload
pipeline: train quantize upload

## Remove generated artifacts (keeps venv and data)
clean:
	rm -rf "$(ADAPTER_PATH)" "$(HF_OUTPUT)" "$(F16_GGUF)" "$(Q4_GGUF)"
	@echo "Cleaned generated artifacts."

## Remove everything including venv and llama.cpp
clean-all: clean
	rm -rf "$(VENV)" "$(LLAMA_CPP)"
	@echo "Full clean complete."

help:
	@echo ""
	@echo "Thousands-Eye — Gemma 4 Ethical Hacking Fine-Tune"
	@echo ""
	@echo "  make setup          Create Python 3.12 venv and install dependencies"
	@echo "  make install        Install dependencies into existing venv"
	@echo "  make train          Run MLX LoRA fine-tuning"
	@echo "  make fuse           Fuse adapters into HF format"
	@echo "  make quantize       Fuse + convert to GGUF Q4_K_M"
	@echo "  make upload         Upload GGUF to Hugging Face Hub (Ollama/llama.cpp)"
	@echo "  make upload-hf      Upload safetensors to Hugging Face Hub (vLLM/Transformers)"
	@echo "  make upload-dataset Upload train/valid JSONL to HF dataset"
	@echo "  make ollama         Create Ollama model from Modelfile"
	@echo "  make ollama-push    Copy and push model to Ollama registry"
	@echo "  make pipeline       Full run: train -> quantize -> upload"
	@echo "  make clean          Remove generated artifacts"
	@echo "  make clean-all      Remove artifacts, venv, and llama.cpp"
	@echo ""
	@echo "invoke-sunstrike integration:"
	@echo "  export OLLAMA_MODEL=thousands-eye && ./sunstrike"
	@echo "  or: ollama run hf.co/$(HF_USERNAME)/$(REPO_NAME):Q4_K_M"
	@echo ""
