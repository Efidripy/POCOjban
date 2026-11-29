**English** · [Русский](ru/HANDOFF.md)

# Project handoff

Snapshot: **29 November 2026**.

## Purpose

Bring Ubuntu Touch on the POCO M5s `2207117BPG` to the point of being a reliable phone. The immediate priority is to finish protecting the current working state, then continue hardware integration.

## What is known

- Lomiri, touch, USB ADB, an ext4 profile, Wi-Fi and HTTPS over IPv4 work.
- Sound, calls, SMS, mobile data, sensors, battery, Bluetooth, GPS, cameras with video and the flashlight are (partially) confirmed: [how and why](HARDWARE.md).
- The modem runs on in-memory copies of the factory partitions: what it writes itself is lost at reboot; calls, SMS and data still work. MMS is not tested.
- There were unexplained reboots; some apps are slow, and a dual-stack TUN triggers a kernel defect.
- A full backup has been taken and verified on PC; restoration on the phone has not been accepted.

## Next steps

1. Check the [feature matrix](STATUS.md) and source availability with the maintainer.
2. Before risky changes (boot, partitions, NVRAM), confirm rollback and its limitations.
3. Prefer changes without reflashing and test each one with a reboot.
4. Complete one subsystem at a time with a separate physical acceptance criterion.

Continuing on another phone will require its own model and variant information, base firmware, legally obtained vendor components and a verified rollback. This document does not replace those inputs and does not contain private data from the test device.

## Map of public materials

[Status](STATUS.md) → [architecture](ARCHITECTURE.md) → [hardware](HARDWARE.md) → [roadmap](ROADMAP.md) → [lessons](LESSONS.md) → [sources](SOURCES.md).

The hardware add-on scripts, the installer and part of the [base layer](BASE.md) are published; a portable build is not. Raw logs, local directories, backups, identifiers and keys remain outside the public repository.
