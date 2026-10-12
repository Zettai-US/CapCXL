#!/bin/sh
set -eu
stage=/root/capcxl-ddr-20261011
exec python3 "$stage/tools/activate_capcxl_memory.py" \
  --driver-dir "$stage/driver-ceu-20261012" \
  --evidence "$stage/evidence/activate-$(date -u +%Y%m%dT%H%M%SZ)-$$"
