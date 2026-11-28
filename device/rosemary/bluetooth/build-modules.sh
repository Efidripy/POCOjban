#!/bin/sh
# Build the Bluetooth modules the boot 448 kernel lacks (CONFIG_BT and RFKILL
# are off in it). Built-in code is untouched. Run in WSL: build-modules.sh OUT
set -eu
here=$(cd "$(dirname "$0")" && pwd)
b=${POCOJBAN_CACHE:-$HOME/.cache/pocojban}
src=$b/kernel-source-037
ref=$b/kernel-build-037-linkcheck   # its .config equals /proc/config.gz of the phone
o=$b/bt-modules-448
out=${1:?usage: $0 OUTPUT_DIR}
PATH=$b/config-003-20261118/clang-r416183b/bin:$PATH

# CONFIG_RFKILL_MODULE makes bluetooth.ko use the real rfkill calls, not the stubs.
mk() { make -C "$src" O="$o" ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm \
    OBJCOPY=llvm-objcopy CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- \
    CONFIG_RFKILL=m KCFLAGS=-DCONFIG_RFKILL_MODULE=1 "$@"; }

mkdir -p "$o" "$out"
cp "$ref/.config" "$o/.config"; cp "$ref/Module.symvers" "$o/Module.symvers"
"$src/scripts/config" --file "$o/.config" -m BT -m BT_HCIVHCI -e BT_BREDR -e BT_LE -e BT_HS \
    -m BT_RFCOMM -e BT_RFCOMM_TTY -m BT_HIDP -m BT_BNEP
mk olddefconfig >/dev/null
mk -j"$(nproc)" modules_prepare >"$o/prepare.log" 2>&1

rm -rf "$o/bluetooth-patched"; cp -r "$src/net/bluetooth" "$o/bluetooth-patched"
patch -d "$o/bluetooth-patched" -p1 < "$here/no-sync-train.patch"

extra=
for m in crypto net/rfkill "$o/bluetooth-patched" drivers/bluetooth; do
    mk -j"$(nproc)" M="$m" KBUILD_EXTRA_SYMBOLS="$extra" modules >"$o/build-${m##*/}.log" 2>&1 ||
        { tail -15 "$o/build-${m##*/}.log"; exit 1; }
    for f in "$o/$m/Module.symvers" "$src/$m/Module.symvers" "$m/Module.symvers"; do
        case "$f" in /*) [ -f "$f" ] && extra="$extra $f" ;; esac
    done
done
for f in "$o"/crypto/ecdh_generic.ko "$o"/net/rfkill/rfkill.ko "$o"/bluetooth-patched/bluetooth.ko \
    "$o"/bluetooth-patched/*/*.ko "$o"/drivers/bluetooth/hci_vhci.ko; do
    llvm-strip --strip-debug -o "$out/${f##*/}" "$f"
done
ls "$out"
