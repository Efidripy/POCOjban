**English** · [Русский](ru/BASE.md)

# The base layer: kernel and container

What the phone runs underneath the hardware add-on, as far as it is published. Checked against the test phone on 29 November 2026.

> [!WARNING]
> This is not a complete recipe. You cannot build a bootable POCOjban from these files alone.

## Kernel

The phone runs an unmodified LineageOS kernel: the only difference between the build tree and that commit is one blank line in `fs/pstore/ram.c`. The build configuration is byte-for-byte equal to the phone's `/proc/config.gz`. Bluetooth is off in it and comes as [modules](HOWTO-HARDWARE.md).

- Source: [LineageOS android_kernel_xiaomi_mt6785 @ 30485853](https://github.com/LineageOS/android_kernel_xiaomi_mt6785/tree/30485853fa89e394dbc3852b1e79c11a8b74f28c) (4.19.325-cip136-st20).
- Full configuration from the phone: [rosemary-4.19.325.config](../kernel/rosemary-4.19.325.config).
- Fragments it was assembled from: [halium](../kernel/fragments/halium.config), [first-ui](../kernel/fragments/first-ui.config), [build-ui](../kernel/fragments/build-ui.config), [ui-security](../kernel/fragments/ui-security.config).
- Compiler: [Android clang prebuilts](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/), r416183b.

```sh
# in the kernel tree; clang r416183b from the Android prebuilts on PATH
mkdir -p out
cp /path/to/rosemary-4.19.325.config out/.config
mk() { make O=out ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy \
    CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- "$@"; }
mk olddefconfig
mk -j"$(nproc)" Image.gz
```

These commands follow our module build script. A clean rebuild from this page has not been repeated, and packing the result into a boot image is not published.

## Patches

| File | What it does | On the test phone |
|---|---|---|
| [0200-lxc-apparmor-integer-enabled.patch](../base/lxc/0200-lxc-apparmor-integer-enabled.patch) | LXC 5.0.3 (Ubuntu `5.0.3-2ubuntu7.3`): accept the old kernel answer `1` as "AppArmor is enabled"; without it the container is not confined | installed, same file hash as our build |
| [0001-restrict-mount-helper.patch](../base/patches/0001-restrict-mount-helper.patch) | `lxc-android-config`: mount only vendor, read-only; no guessing of partitions | present |
| [0002-restrict-initrd-mounts.patch](../base/patches/0002-restrict-initrd-mounts.patch) | Halium initramfs: the same restriction at the early stage | part of the boot ramdisk, not re-checked |
| [0003-confine-android-launch.patch](../base/patches/0003-confine-android-launch.patch) | Android container: AppArmor profile, read-only sysfs, controlled init start | present; the live container config was changed further later |
| [lomiri-indicator-network-wlan-fallback.patch](../base/patches/lomiri-indicator-network-wlan-fallback.patch) | `lomiri-indicator-network` (commit 4d0ef3): use NetworkManager for Wi-Fi when URfkill has no WLAN radio | running |
| [v2raya-2.5.16-tun-dns.patch](../base/patches/v2raya-2.5.16-tun-dns.patch) | v2rayA 2.5.16: DNS through policy routing in TUN mode | not installed now; does not fix the kernel defect with dual-stack TUN |

## Configuration files

- [fstab.rosemary](../base/config/fstab.rosemary): mounts vendor read-only
- [lxc-first-ui.conf](../base/config/lxc-first-ui.conf): container limits
- [lxc-pocojban-first-ui.apparmor](../base/config/lxc-pocojban-first-ui.apparmor): AppArmor profile that denies the block devices
- [10-first-ui.conf](../base/config/10-first-ui.conf): systemd drop-in for the container
- [mount-android-partitions-first-ui.conf](../base/config/mount-android-partitions-first-ui.conf): mount order
- [mount-android-vendor-first.service](../base/config/mount-android-vendor-first.service): unit that mounts vendor first

## Still missing

The `pocojban-first-ui` helper and its verification hook, the vendor mount helper, the boot image builders, the rootfs and userdata installation steps and the backup tools. Closed Xiaomi and MediaTek files are never published.

## Licenses

Each patch and kernel file is under the license of the project it changes (Linux: GPL-2.0; LXC: LGPL-2.1+; indicator: GPL-3.0; v2rayA: AGPL-3.0), not under the MIT license of this repository. Texts: [GPL-2.0](../LICENSES/GPL-2.0.txt), [GPL-3.0](../LICENSES/GPL-3.0.txt).
