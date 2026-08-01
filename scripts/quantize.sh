#!/bin/bash
set -e

# Fuse MLX adapters and quantize to GGUF using llama.cpp
# Run from repository root: ./scripts/quantize.sh

echo "Starting adapter fusion and GGUF quantization for thousands-eye..."

# Configuration
MODEL="google/gemma-4-E2B-it"
ADAPTER_PATH="./thousands_eye_adapters"
HF_OUTPUT="./thousands-eye-hf"
F16_GGUF="./thousands-eye-f16.gguf"
Q4_GGUF="./thousands-eye-Q4_K_M.gguf"
LLAMA_CPP_DIR="./llama.cpp"

# Step 1: Fuse MLX adapters to Hugging Face format
echo "Step 1/4: Fusing MLX adapters..."
if [ ! -d "$ADAPTER_PATH" ]; then
    echo "ERROR: Adapter directory $ADAPTER_PATH not found"
    echo "Run ./scripts/train.sh first to generate adapters"
    exit 1
fi

mlx_lm.fuse \
  --model "$MODEL" \
  --adapter-path "$ADAPTER_PATH" \
  --save-path "$HF_OUTPUT"

echo "Adapters fused to Hugging Face format: $HF_OUTPUT"

# Step 2: Clone llama.cpp if not present
if [ ! -d "$LLAMA_CPP_DIR" ]; then
    echo "Step 2/4: Cloning llama.cpp repository..."
    git clone https://github.com/ggml-org/llama.cpp "$LLAMA_CPP_DIR"
    pip install -r "$LLAMA_CPP_DIR/requirements.txt"
else
    echo "Step 2/4: llama.cpp repository already exists"
fi

# Step 3: Convert Hugging Face model to FP16 GGUF
echo "Step 3/4: Converting to FP16 GGUF..."
python "$LLAMA_CPP_DIR/convert_hf_to_gguf.py" "$HF_OUTPUT" \
  --outfile "$F16_GGUF" \
  --outtype f16

echo "FP16 GGUF created: $F16_GGUF"

# Step 4: Quantize to Q4_K_M (4-bit)
echo "Step 4/4: Quantizing to Q4_K_M (4-bit)..."
if [ ! -f "$LLAMA_CPP_DIR/build/bin/llama-quantize" ]; then
    echo "Building llama.cpp binaries..."
    cmake -B "$LLAMA_CPP_DIR/build" -S "$LLAMA_CPP_DIR" -DCMAKE_BUILD_TYPE=Release -DGGML_METAL=ON
    cmake --build "$LLAMA_CPP_DIR/build" --config Release -j$(sysctl -n hw.logicalcpu) --target llama-quantize
fi

"$LLAMA_CPP_DIR/build/bin/llama-quantize" "$F16_GGUF" "$Q4_GGUF" Q4_K_M

echo ""
echo "Quantization complete!"
echo "GGUF files created:"
echo "  FP16:   $F16_GGUF"
echo "  Q4_K_M: $Q4_GGUF"
echo ""
echo "Next step: Run ./scripts/upload.sh to publish to Hugging Face Hub"
