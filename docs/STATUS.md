**English** · [Русский](ru/STATUS.md)

# Project status

Date: **29.11.2026**. The checks below apply to one test POCO M5s `2207117BPG`. They do not confirm compatibility with another device variant.
“Partially confirmed” means a specific observed result. “Started” means investigation is underway, but functional acceptance has not been passed. “Planned” means there is no confirmed test result.

## Matrix

| Subsystem | Status | Observed result and remaining work |
|---|---|---|
| Ubuntu Touch / Lomiri boot | Partially confirmed | The desktop is reached; all hardware is ready at about 65 seconds. There have been spontaneous reboots with no established cause. |
| Display and touch | Partially confirmed | Image and touch work. Edge geometry and all gestures need testing. |
| Internal storage | Partially confirmed | The ext4 profile persists across boots. |
| Backup and recovery | Started | A full user partition copy was taken and verified by hashes on a PC. Recovery on the phone has not been tested; automatic recovery is blocked by an unfinished file system journal. |
| USB ADB | Partially confirmed | Authorized shell, available early in boot. The connection recovers after reconnecting the cable. |
| Wi-Fi / internet | Partially confirmed | Connectivity and HTTPS over IPv4 work. Long-term tests are needed. |
| Battery and charging | Partially confirmed | Percentage survives reboot; charges from a wall adapter (about 9 W). Fast charging, accuracy, and idle drain have not been tested. |
| Audio | Partially confirmed | Both speakers and the microphone; calls with and without speakerphone. Headset not tested. |
| Sensors | Partially confirmed | Auto-rotation, gyroscope, light, vibration, and buttons work. The compass follows rotation; accuracy is unconfirmed. Proximity does not work. |
| Sleep and display | Partially confirmed | The panel turns off, the phone sleeps automatically without a cable, and double tap wakes the screen. The button and double tap wake it from sleep. Battery drain has not been tested. |
| Bluetooth | Partially confirmed | Adapter at boot, pairing, audio to headphones. Headset microphone and reconnection not tested. |
| GPS | Partially confirmed | On an open terrace the app receives positions, and the map located the house. There may be no fix indoors. Time to fix and movement have not been tested. |
| Cameras | Partially confirmed | Photos with the main and front cameras, video with sound, flashlight. Recording starts after a delay of about 1,2 s; the wide-angle lens does not work. |
| Modem, calls, SMS, mobile internet | Partially confirmed | LTE registration, incoming and outgoing calls, SMS, mobile internet. Works after every reboot. The modem gets a fresh in-memory copy of its factory data; the originals are not changed, and what the modem writes itself is lost at reboot. MMS not tested. |
| Application startup | Started | Store apps and the calculator hung before the first frame; the cause was found and fixed, and the owner confirmed that they open; delays have not yet been measured. |
| VPN / TUN | Started, known defect | Dual-stack TUN caused crashes and reboots. The IPv4 workaround is not a kernel fix. |

## Evidence limitations

The table summarizes developer observations from a closed laboratory environment, on a test boot image with elevated diagnostic privileges. Raw phone logs and backups are not published. Independent reproducibility is not provided: portable sources and the build process are being prepared. Explanations are in the [hardware description](HARDWARE.md).

Rebooting the working base has been tested, but there is no accepted recovery yet. Internal experiment numbers are not public firmware versions.
