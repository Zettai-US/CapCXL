#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 /path/to/memcached" >&2
  exit 2
fi

source "$(dirname "$0")/capcxl-env.sh"

cd "$1"
./autogen.sh >/dev/null 2>&1 || true
./configure CC="$CC" CFLAGS="$CFLAGS" LDFLAGS="$LDFLAGS"
make -j"$(nproc)"
