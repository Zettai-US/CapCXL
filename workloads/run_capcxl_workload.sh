#!/usr/bin/env bash
# SPDX-License-Identifier: MIT

set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "usage: $0 <workload> [args...]" >&2
  exit 2
fi

export CAPCXL_ENABLE="${CAPCXL_ENABLE:-1}"
export CAPCXL_ENABLE_LAM="${CAPCXL_ENABLE_LAM:-1}"
export CAPCXL_MMIO="${CAPCXL_MMIO:-/sys/bus/pci/devices/0000:15:00.0/resource0}"
export CAPCXL_MIN_REGION="${CAPCXL_MIN_REGION:-4096}"

exec "$@"
