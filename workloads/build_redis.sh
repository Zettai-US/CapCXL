#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 /path/to/redis" >&2
  exit 2
fi

source "$(dirname "$0")/capcxl-env.sh"

cd "$1"
make distclean >/dev/null 2>&1 || true
make -j"$(nproc)" CC="$CC" CFLAGS="$CFLAGS" LDFLAGS="$LDFLAGS"
