**English** · [Русский](ru/SOURCES.md)

# Sources, firmware and tools

These links help with studying and reproducing the development work. None of the listed archives is ready-made POCOjban firmware. Before downloading, check the source, terms of use, model and compatibility.

## Documentation and tools

| Project / owner | Link | Purpose |
|---|---|---|
| UBports | [Porting guide](https://docs.ubports.com/en/latest/porting/) | Ubuntu Touch architecture and port requirements |
| Halium | [Documentation](https://docs.halium.org/en/latest/) | Android HAL and Linux userspace compatibility |
| Google / Android | [Platform Tools](https://developer.android.com/tools/releases/platform-tools) | ADB and Fastboot; the version used must be recorded for each test |
| OpenStore | [Catalog](https://open-store.io/) | Ubuntu Touch applications |
| UBports | [Package repository](https://repo.ubports.com/) | Packages, versions and signed indexes |
| UBports | [Jenkins](https://ci.ubports.com/) | Build artifacts; old jobs may disappear |
| v2rayA | [Official releases](https://github.com/v2rayA/v2rayA/releases) | Optional VPN/proxy interface; see the TUN limitation in the [lessons](LESSONS.md) |
| Magisk | [Official releases](https://github.com/topjohnwu/Magisk/releases) | Used during Android preparation; not required to read or check this repository |

## Sources of the published base files

| Source | What for |
|---|---|
| [LineageOS kernel @ 30485853](https://github.com/LineageOS/android_kernel_xiaomi_mt6785/tree/30485853fa89e394dbc3852b1e79c11a8b74f28c) | the phone's kernel source |
| [Android clang prebuilts](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/) | compiler r416183b |
| [UBports: standalone kernel build](https://docs.ubports.com/en/latest/porting/build_and_boot/standalone_kernel_build.html) | origin of the Halium config fragment |
| [Ubuntu source: lxc 5.0.3-2ubuntu7.3](https://launchpad.net/ubuntu/+source/lxc/1:5.0.3-2ubuntu7.3) | base for the LXC patch |
| [Halium initramfs-tools](https://github.com/Halium/initramfs-tools-halium) | early boot scripts |
| [lomiri-indicator-network](https://gitlab.com/ubports/development/core/lomiri-indicator-network) | network indicator source |
| [v2rayA 2.5.16](https://github.com/v2rayA/v2rayA/tree/v2.5.16) | base for the TUN DNS patch |
| [AOSP mkbootimg](https://android.googlesource.com/platform/system/tools/mkbootimg/) | unpacking and packing boot images |
| [bluebinder](https://github.com/mer-hybris/bluebinder) | Bluetooth bridge to the Android service |
| [LineageOS: proprietary-files.txt](https://github.com/LineageOS/android_device_xiaomi_rosemary/blob/5fb8bf1da13ce4f2501d10ab9a62ffbfe953b2e0/proprietary-files.txt) | list of closed vendor files (the files are not here) |
| [MiCode: rosemary.dts](https://github.com/MiCode/Xiaomi_Kernel_OpenSource/blob/7094834e4fca19af2ca43a752debf95c0022b949/arch/arm64/boot/dts/mediatek/rosemary.dts) | manufacturer device tree |
| [Volla: AppArmor backport](https://gitlab.com/ubports/porting/reference-device-ports/android11/volla-phone-22/kernel-volla-mt6768/-/commit/2604892d8149b3d2504ce896bb1f24a6bea0e7d8) | studied, **not applied** to the phone kernel |
| [LoneHydra: rosemary images](https://github.com/LoneHydra/ubuntu-touch_rosemary_images) | studied for comparison |
| [KYRYLOSALOHUB: Halium-rosemary](https://github.com/KYRYLOSALOHUB/Halium-rosemary) | studied for comparison |
| [Ubuntu Touch devices](https://devices.ubuntu-touch.io/) | official device list |

## Manufacturer firmware

Historical global MIUI package for the `rosemary_p_global` variant:

[Xiaomi V14.0.17.0.TFFMIXM — fastboot archive](https://cdnorg.d.miui.com/V14.0.17.0.TFFMIXM/rosemary_p_global_images_V14.0.17.0.TFFMIXM_20241217.0000.00_13.0_global_e6f691d94a.tgz).

The URL points to a Xiaomi distribution domain. The archive contents, signature and checksum have not been rechecked for the current public release. The link is not a recommendation to flash the package on an arbitrary `rosemary`. The archive is not mirrored and is not covered by the POCOjban license. The bootloader locking script must not be used.

## Components of the investigated base

| Component | Pinned source | Historical SHA-256 |
|---|---|---|
| Ubuntu Touch ARM64 rootfs 24.04-2.2 | [UBports archive](https://system-image.ubports.com/pool/rootfs-4245994eb1eb8ac18c7db218e757119357358ce2e161e25e58d3c917dc69be62.tar.xz) | `977ff012950e4735733ebbbe7644cd8b636f0d3150fddcd5f76a63c72bd1d6fa` |
| Halium 12 generic ARM64, CI 1346 | [Jenkins archive](https://ci.ubports.com/job/UBportsCommunityPortsJenkinsCI/job/ubports%252Fporting%252Fcommunity-ports%252Fjenkins-ci%252Fgeneric_arm64/job/halium-12.0/1346/artifact/halium_halium_arm64.tar.xz) | `0b0a951bff4b0dc08ce623e43b64a180c2e2b4cf6dd3d10b4470bc4603d6f2d0` |
| Halium dynparts initramfs ARM64 | [Halium release](https://github.com/Halium/initramfs-tools-halium/releases/download/dynparts/initrd.img-touch-arm64) | `da1073d025e3ffca88b70463841509260e364771ce0733ed76a0b6eaf7eedc8e` |

The hashes come from the developer's checks and were not recalculated when this page was prepared. The UBports signature chain for the rootfs was historically checked; the original trusted certificate was not independently verified. Cryptographic signatures for the Halium GSI and initramfs have not been confirmed. These inputs require device-specific adaptation.

## Source code for investigation

| Owner / project | Revision | Limitation |
|---|---|---|
| MiCode — [Xiaomi Kernel OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource) | Branch `rosemary-r-oss`, commit `7094834e4fca19af2ca43a752debf95c0022b949` | Historical Android R kernel; an exact match to the current M5s vendor has not been confirmed |
| LineageOS — [device xiaomi rosemary](https://github.com/LineageOS/android_device_xiaomi_rosemary) | `5fb8bf1da13ce4f2501d10ab9a62ffbfe953b2e0` | Android device source; not evidence that Ubuntu Touch works |
| LineageOS — [kernel xiaomi mt6785](https://github.com/LineageOS/android_kernel_xiaomi_mt6785) | `30485853fa89e394dbc3852b1e79c11a8b74f28c` | The kernel on the test phone is built from it ([base layer](BASE.md)) |
| UBports — [generic adaptation build tools](https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools) | `262bf2c97906058f0ce5276c354f13a05a6d7400` | Investigated recipe; not a portable POCOjban build |
| Halium — [Android manifest](https://github.com/Halium/android/blob/07e1ae2cec9108932f87085f80ae581a6c819f2d/default.xml) | `07e1ae2cec9108932f87085f80ae581a6c819f2d` | The root commit does not pin the floating branches of all components |
| UBports Community Ports — [Redmi Note 10S donor](https://gitlab.com/ubports/porting/community-ports/android11/xiaomi-redmi-note-10s/xiaomi-rosemary) | `35768c544518bfaf7572906cd97b910ad093cff4` | Donor from a different model; the shared `rosemary` name does not prove M5s compatibility |

The GPL and component-specific headers apply to the kernel and individual components; device sources and tools may be subject to Apache-2.0 and other terms. Licenses and the complete resolved manifest must be checked when porting each component. This document's MIT license does not license third-party code or proprietary blobs.
