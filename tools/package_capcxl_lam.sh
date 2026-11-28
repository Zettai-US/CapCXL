#!/bin/bash
set -euo pipefail
[ "$#" = 1 ] || { echo "Usage: $0 BUILD_DIRECTORY" >&2; exit 2; }
b=$(realpath "$1")
repo=$(cd -- "$(dirname -- "$0")/.." && pwd)
src=$b/linux
release=6.18.0-rc5-capcxl-lam-20261017
[ "$(cat "$b/kernel-build.exit")" = 0 ]
[ "$(cat "$src/include/config/kernel.release")" = "$release" ]
mkdir -p "$b/stage/driver" "$b/stage/cxl/core" "$b/install/boot"
cp "$repo"/sw/driver/*.[ch] "$repo/sw/driver/Makefile" "$b/stage/driver/"
make -C "$b/stage/driver" KDIR="$src" CXL_SRC="$src/drivers/cxl" CXL_SYMBOLS= -j8 > "$b/driver-build.log" 2>&1
for name in capcxl_memory_ctl capcxl_memory_test capcxl_memory_bench test_capcxl_policy capcxl_lam_memory_test; do
    gcc -O2 -static -Wall -Wextra -Werror -pthread "$b/stage/driver/$name.c" -o "$b/stage/driver/${name//_/-}"
done
"$b/stage/driver/test-capcxl-policy" > "$b/policy-test.log"
make -C "$src" -j8 modules_install INSTALL_MOD_PATH="$b/install" INSTALL_MOD_STRIP=1 > "$b/modules-install.log" 2>&1
# All CXL modules in the activation stage come from the signed install tree.
for name in cxl_core cxl_port cxl_pmem cxl_acpi cxl_mem; do
    path="drivers/cxl/$name.ko"
    dest="$b/stage/cxl/$name.ko"
    if [ "$name" = cxl_core ]; then path="drivers/cxl/core/$name.ko"; dest="$b/stage/cxl/core/$name.ko"; fi
    zstd -q -d -c "$b/install/lib/modules/$release/kernel/$path.zst" > "$dest"
done
strip --strip-debug "$b/stage/driver/capcxl_memory.ko"
"$src/scripts/sign-file" sha512 "$src/certs/signing_key.pem" "$src/certs/signing_key.x509" "$b/stage/driver/capcxl_memory.ko"
mkdir -p "$b/install/lib/modules/$release/extra"
zstd -q -c "$b/stage/driver/capcxl_memory.ko" > "$b/install/lib/modules/$release/extra/capcxl_memory.ko.zst"
cp "$src/arch/x86/boot/bzImage" "$b/install/boot/vmlinuz-$release"
cp "$src/System.map" "$b/install/boot/System.map-$release"
cp "$src/.config" "$b/install/boot/config-$release"
cd "$src"
srctree="$src" SRCARCH=x86 CC=gcc HOSTCC=gcc MAKE=make scripts/package/install-extmod-build "$b/install/usr/src/linux-headers-$release" > "$b/headers-install.log" 2>&1
cp .config "$b/install/usr/src/linux-headers-$release/"
mkdir -p "$b/install/usr/src/linux-headers-$release/drivers/cxl"
cp drivers/cxl/*.h "$b/install/usr/src/linux-headers-$release/drivers/cxl/"
ln -sfn "/usr/src/linux-headers-$release" "$b/install/lib/modules/$release/build"
# Keep the same open NVIDIA module version as the installed user-space driver.
make -C "$b/nvidia-595.99.02" -j8 KERNEL_UNAME="$release" SYSSRC="$src" SYSOUT="$src" modules > "$b/nvidia-build.log" 2>&1
mkdir -p "$b/install/lib/modules/$release/updates/dkms"
for name in nvidia nvidia-drm nvidia-modeset nvidia-uvm nvidia-peermem; do
    f="$b/nvidia-595.99.02/$name.ko"
    [ "$(modinfo -F version "$f")" = 595.99.02 ]
    strip --strip-debug "$f"
    "$src/scripts/sign-file" sha512 "$src/certs/signing_key.pem" "$src/certs/signing_key.x509" "$f"
    zstd -q -c "$f" > "$b/install/lib/modules/$release/updates/dkms/$name.ko.zst"
done
make -C "$src" M="$b/unvme-0.5.0-3" -j8 modules > "$b/unvme-build.log" 2>&1
for name in unvme unvme-pci; do
    f="$b/unvme-0.5.0-3/$name.ko"
    strip --strip-debug "$f"
    "$src/scripts/sign-file" sha512 "$src/certs/signing_key.pem" "$src/certs/signing_key.x509" "$f"
    zstd -q -c "$f" > "$b/install/lib/modules/$release/updates/dkms/$name.ko.zst"
done
depmod -b "$b/install" "$release" > "$b/depmod.log" 2>&1
printf '0\n' > "$b/package.exit"
