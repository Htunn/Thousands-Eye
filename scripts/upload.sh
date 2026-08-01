#!/bin/bash
set -e

# Upload thousands-eye GGUF model to Hugging Face Hub
# Run from repository root: ./scripts/upload.sh

echo "Uploading thousands-eye GGUF model to Hugging Face Hub..."

# Configuration
HF_USERNAME="htunn"
REPO_NAME="thousands-eye-gguf"
GGUF_FILE="./thousands-eye-Q4_K_M.gguf"

# Verify GGUF file exists
if [ ! -f "$GGUF_FILE" ]; then
    echo "ERROR: GGUF file not found: $GGUF_FILE"
    echo "Run ./scripts/quantize.sh first to generate the GGUF file"
    exit 1
fi

# Check if user is logged in to Hugging Face
if ! hf auth whoami &> /dev/null; then
    echo "ERROR: Not logged in to Hugging Face"
    echo "Please run: hf auth login"
    exit 1
fi

echo "Upload configuration:"
echo "  Repository: $HF_USERNAME/$REPO_NAME"
echo "  File:       $GGUF_FILE"
echo "  Size:       $(du -h $GGUF_FILE | cut -f1)"
echo ""

echo "Uploading... (this may take several minutes)"
hf upload "$HF_USERNAME/$REPO_NAME" \
  "$GGUF_FILE" \
  thousands-eye-Q4_K_M.gguf

echo ""
echo "Upload complete!"
echo "Model available at: https://huggingface.co/$HF_USERNAME/$REPO_NAME"
echo ""
echo "To run with Ollama:"
echo "  ollama run hf.co/$HF_USERNAME/$REPO_NAME:Q4_K_M"
echo ""
echo "To create custom Ollama model (invoke-sunstrike backend):"
echo "  ollama create thousands-eye -f Modelfile"
echo "  export OLLAMA_MODEL=thousands-eye && ./sunstrike"
