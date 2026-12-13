#!/usr/bin/env bash
# Compiles Track C (jesdga95/basalt v0.7.2+, Blackwell sm_120 / 120a-real, qwen4exp)
# strictly inside the frozen `qwen4-engine` Distrobox container with CUDA 13.0.2,
# and provisions Basalt's isolated Python 3.12 server venv at engines/basalt/.venv.
# NEVER uses host nvcc or host Python.
set -euo pipefail

ROOT="/home/para/qwen4-engine"
BOX_NAME="${QWEN4_CONTAINER:-qwen4-engine}"
SRC_DIR="${BASALT_SRC_DIR:-$ROOT/engines/basalt}"
BUILD_DIR="${BASALT_BUILD_DIR:-$SRC_DIR/build}"
JOBS="${MAX_JOBS:-12}"
BUILD_TESTING="${BASALT_BUILD_TESTING:-OFF}"

if [ ! -d "$SRC_DIR" ]; then
  echo "ERROR: Basalt source directory not found: $SRC_DIR" >&2
  exit 1
fi

target_args=""
if [ "$#" -gt 0 ]; then
  targets_quoted=$(printf '%q ' "$@")
  target_args="--target $targets_quoted"
fi

src_q=$(printf '%q' "$SRC_DIR")
build_q=$(printf '%q' "$BUILD_DIR")
jobs_q=$(printf '%q' "$JOBS")
test_q=$(printf '%q' "$BUILD_TESTING")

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

  cd $src_q
  cmake -S . -B $build_q -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DBASALT_MODELS=qwen4exp \
    -DBUILD_TESTING=$test_q \
    -DCMAKE_CUDA_COMPILER=/usr/local/cuda-13.0/bin/nvcc \
    -DCUDAToolkit_ROOT=/usr/local/cuda-13.0 \
    -DCMAKE_CUDA_ARCHITECTURES=120

  cmake --build $build_q $target_args -j $jobs_q

  # Provision isolated Python 3.12 venv at engines/basalt/.venv (auto-discovered by bin/basalt serve)
  if [ ! -x $src_q/.venv/bin/python ]; then
    if command -v uv >/dev/null 2>&1; then
      uv venv --python 3.12 $src_q/.venv
    else
      python3 -m venv $src_q/.venv
    fi
  fi
  if command -v uv >/dev/null 2>&1; then
    uv pip install --python $src_q/.venv/bin/python -r $src_q/requirements.txt
  else
    $src_q/.venv/bin/pip install --no-cache-dir -r $src_q/requirements.txt
  fi

  $src_q/bin/basalt --version
  $src_q/bin/basalt --list-flags | grep -qx -- '--ple-io'
  $src_q/.venv/bin/python -c 'import sys, numpy, jinja2, regex, yaml, tqdm, PIL, pypdf, psutil; assert sys.version_info >= (3, 12); print(\"basalt venv python:\", sys.version.split()[0], \"numpy:\", numpy.__version__)'
  echo '=== BASALT_BUILT_OK ==='
"
