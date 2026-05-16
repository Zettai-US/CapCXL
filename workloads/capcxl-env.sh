#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

CAPCXL_ROOT="${CAPCXL_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CAPCXL_BUILD="${CAPCXL_BUILD:-$CAPCXL_ROOT/build}"
CAPCXL_PASS_SO="${CAPCXL_PASS_SO:-$CAPCXL_BUILD/capcxl-pass/CapCXLPass.so}"
CAPCXL_RUNTIME_A="${CAPCXL_RUNTIME_A:-$CAPCXL_BUILD/capcxl-runtime/libcapcxl_runtime.a}"

export CC="${CC:-clang}"
export CXX="${CXX:-clang++}"

CAPCXL_PASS_FLAGS="-fpass-plugin=$CAPCXL_PASS_SO -Xclang -disable-O0-optnone"
CAPCXL_INCLUDE_FLAGS="-I$CAPCXL_ROOT/sw/runtime"
CAPCXL_LINK_FLAGS="$CAPCXL_RUNTIME_A -pthread"

export CFLAGS="${CFLAGS:-} $CAPCXL_PASS_FLAGS $CAPCXL_INCLUDE_FLAGS"
export CXXFLAGS="${CXXFLAGS:-} $CAPCXL_PASS_FLAGS $CAPCXL_INCLUDE_FLAGS"
export LDFLAGS="${LDFLAGS:-} $CAPCXL_LINK_FLAGS"
export LIBS="${LIBS:-} $CAPCXL_LINK_FLAGS"

if [[ "${CAPCXL_USE_AMX:-0}" == "1" ]]; then
  export CFLAGS="$CFLAGS -march=native -mamx-tile -mamx-int8 -mamx-bf16"
  export CXXFLAGS="$CXXFLAGS -march=native -mamx-tile -mamx-int8 -mamx-bf16"
fi

echo "CAPCXL_ROOT=$CAPCXL_ROOT"
echo "CAPCXL_PASS_SO=$CAPCXL_PASS_SO"
echo "CAPCXL_RUNTIME_A=$CAPCXL_RUNTIME_A"
