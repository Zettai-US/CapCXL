#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 /path/to/llama.cpp" >&2
  exit 2
fi

export CAPCXL_USE_AMX=1
source "$(dirname "$0")/capcxl-env.sh"

src="$1"
build="${CAPCXL_LLM_BUILD:-$src/build-capcxl-amx}"

cmake -S "$src" -B "$build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER="$CC" \
  -DCMAKE_CXX_COMPILER="$CXX" \
  -DCMAKE_C_FLAGS="$CFLAGS" \
  -DCMAKE_CXX_FLAGS="$CXXFLAGS" \
  -DCMAKE_EXE_LINKER_FLAGS="$LDFLAGS" \
  -DGGML_NATIVE=ON

cmake --build "$build" -j"$(nproc)"
