**English** · [Русский](ru/ROADMAP.md)

# Roadmap

Snapshot: **29.11.2026**. A status of “started” does not mean ready for installation.

| Stage | Status | Completion criterion |
|---|---|---|
| First Ubuntu Touch interface | Achieved on the test device | Setup and a working interface physically observed |
| Persistent profile and USB ADB | Partially confirmed | Repeated boots, USB reconnection and settings work reproducibly |
| Full backup | Achieved on PC | Capture, matching hashes and decryption verified |
| Verified restoration | Started | The backup restores the same system and profile; the procedure is tested on the device |
| Battery percentage | Partially confirmed | Values are consistent during discharge and charging |
| Audio, sensors, Bluetooth | Partially confirmed | Headset, reconnection, proximity and compass accuracy tested |
| GPS | Partially confirmed | Time to fix and navigation in motion measured |
| Cameras | Partially confirmed | Start of video recording, all lenses |
| Modem | Partially confirmed | What the modem writes survives a reboot while factory data stays protected; MMS tested |
| UI geometry and latency | Started | Edges are accessible, gestures work, a window appears within a measurable time |
| TUN fix | Started | Cause of the kernel crash identified; tests pass without reboots |
| Portable public build | Started | Inputs and licenses pinned, a clean clone builds according to the documentation |
| Installation release | Planned | Accepted hardware matrix, checksums and verified rollback |

## Immediate sequence

1. Battery drain, fast charging, proximity, headset, wide-angle lens.
2. Protect NVRAM and decide whether the modem may store its settings.
3. Extract portable source components in small changes while checking the public contents.

Storage capacity, reflashing and restoration must be checked for the specific device. A matching codename or partition size is no substitute for checking the model and variant.
