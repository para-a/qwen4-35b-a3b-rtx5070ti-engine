#!/usr/bin/env bash
# Compiles Track B (llama.cpp custom-rtx5070ti-qwen4, Blackwell sm_120a + Zen 5 native)
# strictly inside the frozen `qwen4-engine` Distrobox container with CUDA 13.0.2.
# NEVER uses host nvcc (13.2.78 has sm_120a IQ miscompilation).
set -euo pipefail

ROOT="/home/para/qwen4-engine"
BOX_NAME="${QWEN4_CONTAINER:-qwen4-engine}"
SRC_DIR="${LLAMA_SRC_DIR:-$ROOT/engines/llama.cpp}"
BUILD_DIR="${LLAMA_BUILD_DIR:-$SRC_DIR/build}"
JOBS="${MAX_JOBS:-12}"

if [ "$#" -gt 0 ]; then
  TARGETS=("$@")
else
  TARGETS=(llama-server llama-cli llama-bench llama-perplexity test-backend-ops test-alloc)
fi
targets_quoted=$(printf '%q ' "${TARGETS[@]}")

distrobox enter "$BOX_NAME" -- bash -euo pipefail -c "
  export CUDA_HOME=\"/usr/local/cuda-13.0\"
  export PATH=\"/usr/local/cuda-13.0/bin:\$HOME/.local/bin:\$PATH\"
  export LD_LIBRARY_PATH=\"/usr/local/cuda-13.0/lib64:\${LD_LIBRARY_PATH:-}\"

  nvcc_ver=\$(/usr/local/cuda-13.0/bin/nvcc --version)
  echo \"\$nvcc_ver\"
  if ! echo \"\$nvcc_ver\" | grep -q 'release 13\.0'; then
    echo 'ERROR: expected CUDA 13.0 inside $BOX_NAME, refusing to build!' >&2
    exit 1
  fi

  cd $(printf '%q' "$SRC_DIR")
  cmake -B $(printf '%q' "$BUILD_DIR") -G Ninja \
    -DGGML_CUDA=ON \
    -DCMAKE_CUDA_COMPILER=/usr/local/cuda-13.0/bin/nvcc \
    -DCUDAToolkit_ROOT=/usr/local/cuda-13.0 \
    -DCMAKE_CUDA_ARCHITECTURES=120a \
    -DGGML_CUDA_FA_QUANTS=all \
    -DGGML_NATIVE=ON \
    -DLLAMA_BUILD_TESTS=ON \
    -DLLAMA_BUILD_EXAMPLES=ON \
    -DCMAKE_BUILD_TYPE=Release

  cmake --build $(printf '%q' "$BUILD_DIR") --target $targets_quoted -j $(printf '%q' "$JOBS")
  $(printf '%q' "$BUILD_DIR")/bin/llama-server --version
  echo '=== LLAMA_CPP_BUILT_OK ==='
"
