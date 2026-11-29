**English** · [Русский](ru/ARCHITECTURE.md)

# Architecture

## Goal

A stable Ubuntu Touch installation on the POCO M5s internal storage, with a persistent profile, correct power management, and working devices.

## System layers

```mermaid
flowchart TD
    B[Bootloader and boot partition] --> K[Kernel and initramfs]
    K --> U[Ubuntu Touch userspace]
    K --> H[Android vendor and Halium / LXC]
    H --> C[HAL compatibility layers]
    C --> U
    U --> L[Lomiri and applications]
    D[Internal storage / ext4 profile] --> U
```

**Kernel and initramfs** handle early boot, device access, and mounting system data. Changes to boot require checking the entire image geometry, including embedded metadata.

**Halium and Android vendor** provide interfaces to proprietary hardware components. Exact interface versions, Bionic dependencies, linker namespaces, and individual service permissions matter. The mere presence of a HAL file does not prove that it is registered and working.

**Ubuntu Touch** contains system services, NetworkManager, the Lomiri graphical session, and applications. Window focus, first frame, disk, and HAL problems need to be measured separately.

**Internal storage** preserves the user profile. RAM was used for individual diagnostics and is not the intended permanent system storage.

## Development areas

| Area | Result | Next dependency |
|---|---|---|
| Data protection | Full copy verified on a PC | Recovery accounting for the ext4 journal and a physical test |
| Power | Battery percentage from the stock service | Accuracy, sleep, and low-charge checks |
| HAL | Audio, sensors, Bluetooth, GPS, photos partially | Video, cellular; physical tests |
| UX | Geometry and predictable application startup | Focus, first-frame, and gesture checks |
| Public sources | Reproducible build | Removal of local dependencies and recording all inputs |

More about the subsystems: [hardware bring-up](HARDWARE.md).

The current public repository documents these areas. The hardware adaptation sources are still being prepared for a separate transfer.
