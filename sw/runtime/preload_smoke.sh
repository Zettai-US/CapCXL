#!/usr/bin/env bash
# LD_PRELOAD smoke test: unmodified binaries must run correctly with
# the CapCXL allocator interposed (exhaustion -> libc fallback keeps
# everything alive even with a tiny arena).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SO="$ROOT/build/capcxl-runtime/libcapcxl_malloc.so"

test -f "$SO"

CAPCXL_MALLOC=on CAPCXL_ARENA_BYTES=65536 LD_PRELOAD="$SO" \
  /bin/echo preload-ok | grep -q preload-ok

CAPCXL_MALLOC=on CAPCXL_ARENA_BYTES=65536 LD_PRELOAD="$SO" \
  sh -c 'test "$(printf capcxl)" = capcxl && echo piped | grep -q piped'

echo "PASS: libcapcxl_malloc interposition"
