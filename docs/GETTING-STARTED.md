**English** · [Русский](ru/GETTING-STARTED.md)

# Getting started

Experiments can leave your phone unable to boot or connect. Use only a phone you can afford to lose and know how to restore.

## What you can and cannot do right now

| What you want | Possible? |
|---|---|
| Install Ubuntu Touch on a regular POCO M5s | **No.** Only part of the [base layer](BASE.md) is available; the boot image builders and installation steps are not. |
| A ready-made firmware image | **No, and there will not be one:** it contains proprietary Xiaomi and MediaTek components that we have no right to distribute. |
| Install our add-on (audio, camera, modem, Bluetooth, GPS and the rest) on a phone that already has the base | **Yes:** `tools/install.py`. |
| Understand how the hardware was brought up and reproduce it piece by piece | **Yes:** [the “how it is done” guide](HOWTO-HARDWARE.md). |

## Back up before experiments

```sh
python tools/backup.py ../my-poco-backup            # reads the phone, writes nothing to it
python tools/backup.py ../my-poco-backup --verify   # rechecks the files on the computer
```

It copies the boot, vendor boot, dtbo and vbmeta partitions of both slots and the factory partitions (`nvram`, `nvdata`, `nvcfg`, `persist`, `protect1`, `protect2`, `proinfo`), and compares every file with the SHA-256 computed on the phone. It needs root over ADB: `su` on rooted Android or passwordless `sudo` on Ubuntu Touch. Add `--adb` and `--serial` if needed.

On the test phone under Ubuntu Touch all 19 partitions (548 MiB) were copied and verified in under a minute. The rooted Android path has not been run on a phone.

> [!CAUTION]
> The factory files contain **your** IMEI and calibrations. Never publish or send them. Keep two copies. Restoring is not provided and has not been tested. `super` and `userdata` are not copied.

## Installer requirements

- POCO M5s `rosemary` with vendor firmware `V14.0.17.0.TFFMIXM`, Ubuntu Touch 24.04 on Halium 12, kernel `4.19.325-cip136-st20`;
- the Android container is running, and `sudo -n` works without a password (provided by the laboratory base boot image);
- a computer with Python 3.9+ and `adb`, with the phone connected by USB.

## Installation

From the repository root:

```sh
python tools/install.py check
```

```sh
python tools/install.py install
```

```sh
adb shell sudo reboot
```

`check` only reads and reports everything that differs from the tested phone. `install` copies scripts and systemd services, asks for confirmation, does not flash or format partitions, and does not reboot on its own. If there are multiple devices, add `--serial`. `--force` installs on untested firmware at your own risk: some changes depend on checksums and offsets.

Removal:

```sh
python tools/install.py uninstall
```

The services and their startup configuration are removed; files in `/userdata/system-data/pocojban-*` and user settings remain.

The installer does not build Bluetooth modules: [build-modules.sh](../device/rosemary/bluetooth/build-modules.sh). Factory sensor calibrations are specific to each phone and are not included in the repository.

## What has been tested

One test phone, 29.11.2026: removal, reinstallation over an already configured base, and a reboot, after which all hardware came up. **Installation on a clean base and on a second phone has not been tested.** Removal was not separately tested with a reboot.

## What can go wrong

- Spontaneous reboots have occurred; the cause is not always known.
- The modem operates on copies of factory partitions in memory: the originals are not changed, and what the modem writes itself is lost at reboot. Calls, SMS and mobile data still work after every reboot. If the real partitions are writable, the modem script will refuse to start.
- A different kernel and vendor version: scripts with binary patches will skip their part, and the rest is not guaranteed.

## Help with development

Read the [architecture](ARCHITECTURE.md), [roadmap](ROADMAP.md) and [lessons](LESSONS.md), choose one subsystem and open an issue. Do not send serial numbers, IMEIs, credentials or full diagnostic command output. Before submitting changes, run the check in the [publication policy](PUBLICATION.md).
