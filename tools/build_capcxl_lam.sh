#!/bin/bash
# Rebuild the source snapshot from 6787p:/home/victoryang00/cxl without touching it.
# Usage: tools/build_capcxl_lam.sh SNAPSHOT_DIRECTORY NEW_OUTPUT_DIRECTORY
set -euo pipefail
[ "$#" = 2 ] || { echo "Usage: $0 SNAPSHOT_DIRECTORY NEW_OUTPUT_DIRECTORY" >&2; exit 2; }
repo=$(cd -- "$(dirname -- "$0")/.." && pwd)
snapshot=$(realpath "$1")
output=$(realpath -m "$2")
[ ! -e "$output" ] || { echo 'Output must be new' >&2; exit 2; }
# Exact archive includes the selected source commit; the separate diff preserves
# the user's uncommitted driver edits. Neither original source nor config is edited.
python3 - "$snapshot" <<'PY'
from pathlib import Path
import hashlib,sys
p=Path(sys.argv[1])
expected={'source.tar.gz':'36e10e6b7af56ed862d4087875afc0f46e383010099491477f8b143679383883',
'worktree.patch':'17a1761d56931674791580c73a8548bd2436d0e1c10bae8b5aa759cabdae2827',
'base.config':'0104575c42da7f8931910e6640a21a3e1da4c32c4f62ae6dd1d0da80f89d8f58'}
for name,want in expected.items():
 with (p/name).open('rb') as f: assert hashlib.file_digest(f,'sha256').hexdigest()==want,name
assert (p/'source-commit.txt').read_text().strip()=='69bd7e97c04520f3343614cf3df64c0718d9b5a1'
PY
mkdir -p "$output/linux"
tar -xzf "$snapshot/source.tar.gz" -C "$output/linux"
cd "$output/linux"
patch --fuzz=0 -p1 < "$snapshot/worktree.patch"
patch --fuzz=0 -p1 < "$repo/sw/driver/cxl-6.18-rc5-capcxl-topology.patch"
cp "$snapshot/base.config" .config
scripts/config --set-str LOCALVERSION -capcxl-lam-20261017 --disable LOCALVERSION_AUTO \
    --enable COMPILE_TEST --enable CPU_MITIGATIONS --enable ADDRESS_MASKING \
    --disable DEBUG_INFO --disable DEBUG_INFO_DWARF5 --disable DEBUG_INFO_BTF \
    --disable DEBUG_INFO_BTF_MODULES --enable DEBUG_INFO_NONE \
    --enable MODULE_COMPRESS --enable MODULE_COMPRESS_ZSTD \
    --enable IKCONFIG --enable IKCONFIG_PROC --enable MODULE_SRCVERSION_ALL
make olddefconfig > "$output/configure.log" 2>&1
[ "$(make -s kernelrelease)" = '6.18.0-rc5-capcxl-lam-20261017' ]
# COMPILE_TEST is the upstream opt-in path for LAM with CPU mitigations on.
# Upstream also makes MODVERSIONS depend on !COMPILE_TEST: install a fully
# matching kernel/module set; never reuse an older kernel's modules.
python3 - <<'PY'
from pathlib import Path
s=Path('.config').read_text()
for key in ('ADDRESS_MASKING','COMPILE_TEST','CPU_MITIGATIONS','MODULE_COMPRESS_ZSTD','DEBUG_INFO_NONE'):
 assert 'CONFIG_'+key+'=y\n' in s,key
PY
cp .config "$output/kernel.config"
scripts/diffconfig "$snapshot/base.config" .config > "$output/config.diff"
make -j"${CAPCXL_BUILD_JOBS:-32}" bzImage modules > "$output/kernel-build.log" 2>&1
printf '0\n' > "$output/kernel-build.exit"
echo "Built kernel and matching modules in $output/linux"
