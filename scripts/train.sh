#!/bin/bash
set -e

# Fine-Tune Gemma 4 E2B with MLX LoRA for ethical hacking (thousands-eye)
# Run from repository root: ./scripts/train.sh

echo "Starting MLX LoRA fine-tuning for thousands-eye..."

# Configuration
MODEL="google/gemma-4-E2B-it"
DATA_DIR="./data"
ADAPTER_PATH="./thousands_eye_adapters"
ITERS=600
BATCH_SIZE=1
LEARNING_RATE=1e-4
LORA_LAYERS=16

# Verify data exists
if [ ! -f "$DATA_DIR/train.jsonl" ]; then
    echo "ERROR: $DATA_DIR/train.jsonl not found"
    exit 1
fi

if [ ! -f "$DATA_DIR/valid.jsonl" ]; then
    echo "ERROR: $DATA_DIR/valid.jsonl not found"
    exit 1
fi

echo "Training configuration:"
echo "  Model:         $MODEL"
echo "  Data:          $DATA_DIR"
echo "  Iterations:    $ITERS"
echo "  Batch size:    $BATCH_SIZE"
echo "  Learning rate: $LEARNING_RATE"
echo "  LoRA layers:   $LORA_LAYERS"
echo "  Adapter path:  $ADAPTER_PATH"
echo ""

mlx_lm.lora \
  --model "$MODEL" \
  --data "$DATA_DIR" \
  --train \
  --iters "$ITERS" \
  --batch-size "$BATCH_SIZE" \
  --learning-rate "$LEARNING_RATE" \
  --num-layers "$LORA_LAYERS" \
  --adapter-path "$ADAPTER_PATH"

echo ""
echo "Fine-tuning complete! Adapters saved to: $ADAPTER_PATH"
echo "Next step: Run ./scripts/quantize.sh to fuse adapters and create GGUF"
