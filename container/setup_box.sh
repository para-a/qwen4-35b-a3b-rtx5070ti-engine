#!/usr/bin/env bash
# Creates and provisions the frozen, paru-Syu-immune `qwen4-engine` Distrobox container
# backed by rootless Podman + NVIDIA CDI, with isolated home at /home/para/qwen4-engine/box-home.
# Pinned strictly to CUDA 13.0.2 (TORCH_CUDA_ARCH_LIST=12.0) — NEVER host CUDA or host Python.
set -euo pipefail

ROOT="/home/para/qwen4-engine"
BOX_NAME="qwen4-engine"
IMAGE="localhost/qwen4-cuda130-ubuntu2404:pinned"

echo "=== [1/4] Verifying host Podman, Distrobox, and NVIDIA CDI ==="
command -v podman >/dev/null || { echo "ERROR: podman not installed"; exit 1; }
command -v distrobox >/dev/null || { echo "ERROR: distrobox not installed"; exit 1; }
command -v nvidia-ctk >/dev/null || { echo "ERROR: nvidia-container-toolkit not installed"; exit 1; }
nvidia-ctk cdi list | grep -q "nvidia.com/gpu=all" || {
  echo "ERROR: nvidia.com/gpu=all not found in CDI. Run: sudo systemctl enable --now nvidia-cdi-refresh.path"
  exit 1
}

echo "=== [2/4] Building pinned Ubuntu 24.04 + CUDA 13.0.2 base image ==="
podman build -t "$IMAGE" -f "$ROOT/container/Containerfile" "$ROOT/container"

echo "=== [3/4] Creating isolated Distrobox container ($BOX_NAME) ==="
mkdir -p "$ROOT/box-home"
if ! podman container exists "$BOX_NAME" 2>/dev/null; then
  distrobox create \
    --name "$BOX_NAME" \
    --image "$IMAGE" \
    --home "$ROOT/box-home" \
    --yes \
    --additional-flags "--device nvidia.com/gpu=all --ipc=host --ulimit memlock=-1 --ulimit stack=67108864 --volume $ROOT:$ROOT:rw"
fi

echo "=== [4/4] Provisioning frozen uv Python 3.12 + PyTorch (sm_120) + hf inside $BOX_NAME ==="
distrobox enter "$BOX_NAME" -- bash -euo pipefail -c '
  export ROOT="/home/para/qwen4-engine"
  export PATH="$HOME/.local/bin:/usr/local/cuda-13.0/bin:/usr/local/cuda/bin:$PATH"
  export TORCH_CUDA_ARCH_LIST="12.0"
  export UV_HTTP_TIMEOUT=300
  export UV_CONCURRENT_DOWNLOADS=2

  echo "--- Verifying nvcc 13.0 ---"
  nvcc_ver=$(nvcc --version)
  echo "$nvcc_ver"
  echo "$nvcc_ver" | grep -q "release 13.0" || { echo "ERROR: expected CUDA 13.0, got: $nvcc_ver"; exit 1; }

  if ! command -v uv >/dev/null 2>&1; then
    curl -LsSf https://astral.sh/uv/install.sh | sh
  fi
  uv python install 3.12
  if [ ! -d "$ROOT/box-home/venv" ]; then
    uv venv --python 3.12 "$ROOT/box-home/venv"
  fi
  source "$ROOT/box-home/venv/bin/activate"
  uv pip install --upgrade pip wheel setuptools ninja packaging
  if ! uv pip install torch --index-url https://download.pytorch.org/whl/cu130; then
    echo "WARN: cu130 torch wheel unavailable; trying cu128 (Blackwell sm_120 supported)"
    uv pip install torch --index-url https://download.pytorch.org/whl/cu128
  fi
  uv pip install "huggingface_hub[hf_xet]" hf_transfer safetensors transformers tokenizers sentencepiece protobuf gguf numpy pyyaml rich pydantic pillow

  python -c "import torch; assert torch.cuda.is_available(); print(\"CUDA:\", torch.cuda.is_available(), torch.cuda.get_device_name(0), torch.cuda.get_device_capability(0), \"PyTorch:\", torch.__version__, \"torch.cuda:\", torch.version.cuda)"
  if [ -f "$HOME/.cache/huggingface/token" ]; then
    hf auth whoami
  fi
'
echo "=== DONE: Frozen container $BOX_NAME (CUDA 13.0.2) ready! ==="
