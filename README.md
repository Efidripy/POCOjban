<p align="right"><b>English</b> · <a href="README.ru.md">Русский</a></p>

<h1 align="center">POCOjban</h1>
<p align="center"><b>Ubuntu Touch on the POCO M5s</b><br>an experimental, unofficial port for <code>rosemary</code> (<code>2207117BPG</code>)</p>

<p align="center">
<img src="docs/images/phone-screens.webp" alt="POCO M5s running Ubuntu Touch: boot logo, lock screen and desktop" width="100%">
</p>

<p align="center">
<img src="https://img.shields.io/badge/Ubuntu%20Touch-24.04-E95420?logo=ubuntu&logoColor=white" alt="Ubuntu Touch 24.04">
<img src="https://img.shields.io/badge/Halium-12-5e2750" alt="Halium 12">
<img src="https://img.shields.io/badge/kernel-4.19-333333?logo=linux&logoColor=white" alt="Kernel 4.19">
<img src="https://img.shields.io/badge/status-experimental-orange" alt="Experimental">
<a href="https://github.com/Efidripy/POCOjban/actions/workflows/publication.yml"><img src="https://github.com/Efidripy/POCOjban/actions/workflows/publication.yml/badge.svg" alt="Publication check"></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

> [!WARNING]
> This is a laboratory port, not a daily driver. Experiments can leave a phone without boot or without a network. Use only a phone you can afford to lose and know how to recover.

## Why

To give the POCO M5s a second life with real Linux: the Lomiri desktop, a profile on internal storage and as much of the hardware as possible. The closed Xiaomi and MediaTek drivers stay as Android services inside a container; Ubuntu Touch talks to them through Halium.

## What works

Observed on a single test phone by 29 November 2026. It confirms individual functions, not a finished product.

| | Feature | Notes |
|:-:|---|---|
| ✅ | Boot to Lomiri | all hardware ready about 65 s after power-on |
| ✅ | Screen, touch, auto-rotation |  |
| ✅ | Calls, SMS, mobile data (LTE) | work after every reboot |
| ✅ | Speakers and microphone | calls work both on the earpiece and on speakerphone |
| ✅ | Photo, video with sound, flashlight | main and front cameras |
| ✅ | Wi-Fi, USB ADB | HTTPS over IPv4 tested |
| ✅ | Bluetooth | pairing, audio to headphones |
| ✅ | GPS | position fixes under open sky |
| ✅ | Light sensor, gyroscope, vibration, sleep and wake | compass accuracy not confirmed |
| ⚠️ | Stability | spontaneous reboots happened; not all are explained |
| ❌ | Proximity sensor, wide-angle camera |  |
| ❔ | Fingerprint, MMS, fast charging, headset, battery drain | not working or not tested |

Details: [status matrix](docs/STATUS.md).

## How it fits together

```mermaid
flowchart TB
    A["Apps and Lomiri desktop"] --> U["Ubuntu Touch 24.04"]
    U -->|"libhybris / binder"| C["Android 12 vendor services<br>in an LXC container"]
    U --> K["Linux 4.19 kernel"]
    C --> K
    K --> H["POCO M5s hardware (MediaTek)"]
    S["POCOjban add-on: bring-up scripts and systemd units"] -.-> U
    S -.-> C
```

## Quick start

> [!IMPORTANT]
> The installer adds the hardware layer to a phone that **already runs the same base** (boot image, rootfs, Android container). It does not install Ubuntu Touch, and no ready-made firmware is published.

```sh
python tools/install.py check      # reads only
python tools/install.py install    # asks before changing anything
adb shell sudo reboot
```

It never flashes or formats a partition. Requirements, removal and limits: [getting started](docs/GETTING-STARTED.md).

## Documentation

| Document | What it is for |
|---|---|
| [Getting started](docs/GETTING-STARTED.md) | What you can do with this repository today |
| [Status](docs/STATUS.md) | Working functions, work in progress, limits |
| [How it was done](docs/HOWTO-HARDWARE.md) | Commands, exact hardware, offsets, install and rollback |
| [Hardware notes](docs/HARDWARE.md) | What got in the way, what was done and at what cost |
| [Architecture](docs/ARCHITECTURE.md) | Kernel, Android HAL, Ubuntu Touch and storage |
| [Roadmap](docs/ROADMAP.md) | Priorities and completion criteria |
| [Lessons](docs/LESSONS.md) | Mistakes that must not be repeated |
| [Base layer](docs/BASE.md) | Kernel source and config, container patches, what is still missing |
| [Sources](docs/SOURCES.md) | Vendor firmware, Ubuntu Touch, Halium and tools |
| [Handoff](docs/HANDOFF.md) | Context and next steps |
| [Contributing](CONTRIBUTING.md) | How to help and what never to publish |
| [Publication policy](docs/PUBLICATION.md) | What the repository contains and how it is checked |

## Built with and on

<p align="center">
<img src="https://img.shields.io/badge/Xiaomi-FF6900?style=for-the-badge&logo=xiaomi&logoColor=white" alt="Xiaomi">
<img src="https://img.shields.io/badge/MediaTek-EC9430?style=for-the-badge&logo=mediatek&logoColor=white" alt="MediaTek">
<img src="https://img.shields.io/badge/Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white" alt="Ubuntu">
<img src="https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android">
<img src="https://img.shields.io/badge/Linux-333333?style=for-the-badge&logo=linux&logoColor=white" alt="Linux">
<img src="https://img.shields.io/badge/LXC-2C2C2C?style=for-the-badge&logo=linuxcontainers&logoColor=white" alt="LXC">
<img src="https://img.shields.io/badge/Qt-41CD52?style=for-the-badge&logo=qt&logoColor=white" alt="Qt">
<img src="https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white" alt="Python">
<img src="https://img.shields.io/badge/Shell-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white" alt="Shell">
<img src="https://img.shields.io/badge/Bluetooth-0082FC?style=for-the-badge&logo=bluetooth&logoColor=white" alt="Bluetooth">
<img src="https://img.shields.io/badge/Git-F05032?style=for-the-badge&logo=git&logoColor=white" alt="Git">
<img src="https://img.shields.io/badge/GitHub_Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions">
</p>

<sub>Names and logos belong to their owners and only show what the project runs on or uses. This project is not affiliated with or endorsed by Xiaomi, Canonical, UBports, Google, MediaTek or any of them. Ubuntu Touch is developed by [UBports](https://ubports.com/), the compatibility layer by [Halium](https://halium.org/).</sub>

## What is not here

No installable firmware, no base-layer installer and no full reproducible build: only [part of the base layer](docs/BASE.md) is published. Private test logs, backups, device identifiers and closed Xiaomi or MediaTek components are never published.

## License

Original project material is under the [MIT license](LICENSE). Links to third-party software do not change its license and do not permit distributing closed vendor components.
