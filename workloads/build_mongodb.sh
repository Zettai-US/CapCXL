#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 /path/to/mongo" >&2
  exit 2
fi

source "$(dirname "$0")/capcxl-env.sh"

cd "$1"
python3 buildscripts/scons.py \
  CC="$CC" CXX="$CXX" \
  CCFLAGS="$CFLAGS" CXXFLAGS="$CXXFLAGS" LINKFLAGS="$LDFLAGS" \
  install-mongod -j"$(nproc)"
