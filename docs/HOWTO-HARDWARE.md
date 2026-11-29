**English** · [Русский](ru/HOWTO-HARDWARE.md)

# How it's done: commands, details, offsets

Snapshot **28.11.2026**, one test phone. The reasons and results in simple words are in [description of equipment](HARDWARE.md). Here is what you need to repeat. The scripts themselves are in `device/rosemary/` without changes relative to those installed on the phone.

## What is and what is not here

Included: an add-on that brings up hardware on an already booted Ubuntu Touch, without reflashing.

**No base layer**, without it the scripts will not run:

- laboratory boot image (it also gives root via `sudo -n`, directory `/run/pocojban-probe/` with a copy of Android properties and assistant `start-usb-adb`);
- settings of the LXC container `android` and the service `lxc-android-config`, which creates the cgroup `pocojban-android`;
- instructions for installing rootfs.

This is not an installer. The commands are executed as root on a test phone, which you can restore. Names like `AUDIO-LIVE-448` in the comments are private test logs, they are not published.

## Precise equipment and versions

| What | Meaning |
|---|---|
| Model | POCO M5s `2207117BPG`, device `rosemary` |
| SoC | MediaTek, platform `mt6785` (cpuinfo: MT6785V/CD) |
| Firmware vendor | `POCO/rosemary_p_global/rosemary:12/SP1A.210812.016/V14.0.17.0.TFFMIXM:user/release-keys` (Android 12, VNDK 31) |
| Ubuntu Touch | based on Ubuntu 24.04.5, daily channel; Halium 12 |
| Kernel on the phone | `4.19.325-cip136-st20` |
| Kernel sources | [LineageOS/android_kernel_xiaomi_mt6785](https://github.com/LineageOS/android_kernel_xiaomi_mt6785), revision `30485853fa89e394dbc3852b1e79c11a8b74f28c`; compiler clang r416183b |
| Sound card | `mt6785-mt6359` |
| Speaker Amplifiers | Awinic aw87xxx, I2C `9-0058`, `9-005b` |
| Touchscreen | `fts`, I2C `0-0038` |
| Sensors | `bmi220` (accelerometer and gyroscope), `qmc6308` (compass), `bu27030nuc` (light), `sx932x` (SAR) |
| Vibration motor | Awinic `aw8622`, `/sys/devices/platform/aw8622` |
| Camera sensors (I2C) | `2-001a` main, `4-0010` main two, `2-003a` main three, `4-002d` sub, `4-0021` sub two |
| Charging | `ln8000` (`7-0051`), `bq2597x-standalone` (`7-0065`) |
| NFC | `3-0008` (not tested) |
| Bluetooth and GPS | MediaTek connsys: `/dev/stpbt`, `/dev/stpgps` |

Checksums of files to which edits are associated. A different checksum means different firmware: the offsets must be found again.

| File | SHA-256 |
|---|---|
| `/android/vendor/lib64/libpowerhal.so` | `0ae4d1135cb4cab6359cb0bf4b5ddc8cd3117aee17d00482b34110b1f7a04713` |
| `/android/system/lib/libaudioclient.so` | `d2212389180360bd6a528db4b04b055477e9b8f81324a4f3396380988d36e937` |
| `/android/system/lib64/libaudioclient.so` | `bd33dd0c5192bafee8c17be65349762d2b88327a2b811ad427808620ca8227e3` |
| `/android/vendor/etc/aurisys_config.xml` | `9b1ee714b6ec2f737987b45434606aabf6ba2f209b3adaa4946781ce038993d3` |
| `/usr/lib/aarch64-linux-gnu/libmir1client.so.9` | `ce6c72446db738a4d841ad6fa63e32969dbc659f265cad93aba5a3d76399924b` |

## Two binary edits

The files on the partitions do not change: the corrected copy is mounted on top until a reboot.

### libpowerhal.so: thread occupied an entire core

Thread `mtkScnHandler` calls `checkFPSupdate` (address `0x23a28`) in a loop (start of `0x2eaac`). The function reads fpsgo, which does not exist in this kernel, and returns immediately. The call has been replaced by `sleep(3600)` via PLT (`sleep@plt`, `0x40140`).

| File offset | Was | Became |
|---|---|---|
| `0x2EAD4` | `e00313aa 86450094` (`mov x0, x19; bl checkFPSupdate`) | `00c28152 9a450094` (`mov w0, #3600; bl sleep`) |

Script: [patch-powerhal.py](../device/rosemary/runtime/patch-powerhal.py). It checks the SHA-256 of the entire file and old bytes and does not touch an unknown library. The copy is mounted **inside** the container: mounting on the host side is not visible to the container. Applied by [camera-bringup.sh](../device/rosemary/runtime/camera-bringup.sh). Check: process `mtkpower` has 0 CPU ticks in 10 s, photos are being taken.

### libaudioclient.so (32 bits): video recording was hanging

`camera_service` waited endlessly for AudioFlinger. The `_ZN7android11AudioSystem17get_audio_flingerEv` (Thumb) function is replaced by returning a null pointer:

```text
00 21 01 60 70 47      movs r1, #0 ; str r1, [r0] ; bx lr
```

The offset is not hard-coded: [patch-audioclient.py](../device/rosemary/runtime/patch-audioclient.py) looks for a function by symbol in `.dynsym`. The same technique as in [Halium/hybris-patches PR 84](https://github.com/Halium/hybris-patches/pull/84).

## Subsystems

### Sound - [audio-bringup.sh](../device/rosemary/runtime/audio-bringup.sh)

Video recording froze if any sound played during it (click, notification): the capture died from `start error` from `libtinyalsa`, `stop` did not return. Fix before starting the audio HAL: `amixer -c0 cset name=dsp_captureul1_default_en off` and the same for `dsp_captureraw_default_en` (capture does not go through a non-working DSP). Check: test recording 15 s and `paplay` in the middle; The audio track must be the same length as the video.

1. Allow cgroup `c 116:* rwm`, create nodes `/dev/snd/*` in the container (owner `1000:1000`).
2. `libmisound.so` crashed PulseAudio (heap corruption). In the copy of `aurisys_config.xml`, the `misound` library is replaced by `mtk_bessound`; a copy is mounted in the mount namespace of the init process (`nsenter -t 1 -m`).
3. Routes for both speakers, for `DL1`, `DL2`, `DL3`:

   ```sh
   for dl in DL1 DL2 DL3; do
     for ch in "1 1" "2 2" "3 1" "4 2"; do
       set -- $ch
       amixer -q -c0 cset name="ADDA_DL_CH$1 ${dl}_CH$2" on
     done
   done
   ```

   CH1/CH2 is the top speaker, CH3/CH4 is the bottom speaker (tested with microphones).
4. Crackling: `module-droid-discover` disables deep buffer. In the copy of `/etc/pulse/touch.pa` it is replaced by `module-droid-card-30 voice_virtual_stream=true` and `module-droid-hidl helper=false`, then `pactl set-default-sink sink.deep_buffer`.

Measurement: 1 kHz tone, microphone recording, dropouts over 3 s: old output 11–42, deep buffer 0.

Pitfalls: unloading droid-card at runtime crashes PulseAudio; `set-sink-port` on deep buffer is not implemented; direct `aplay -D hw:0,0` rebooted the phone.

### Sensors - [sensors-bringup.sh](../device/rosemary/runtime/sensors-bringup.sh)

- Nodes `/dev/sensorlist`, `/dev/m_*_misc`, `/dev/hwmsensor`, `/dev/hf_manager` into the container.
- Remount directories `/sys/devices/…` for `m_*_misc` to write inside the container.
- `/sys/class/sensor/m_mag_misc/maglibinfo`: `chown 1000`, mode `644` - otherwise the compass is always 0.
- `/sys/class/sensor/*/*cali`: `chmod u+rw` - otherwise the light sensor is silent.
- Launch `android.hardware.sensors@2.0-service.multihal-mediatek` and restart `sensorfwd`.

**Factory calibration** (data for a specific phone is not included in the repository). First, make a protected copy of the factory partitions: the IMEI is nearby, the loss of this data cannot be restored. From the **copy** (without mounting the partitions) take `nvcfg:/sensor/*.json`, `qst.json` to `pocojban-hardware/calibration/sensor/`. The script puts them in `tmpfs` on `/mnt/vendor/nvcfg/sensor` container.

Proximity (does not work, experiment for further work): `persist:/audio/us_cal_v2` is 448 bytes of text `0x.. 0x..`; they are written to the ALSA `Ultrasound Calibration Ext Data` control, after which `/sys/elliptic/engine/calibration_v2` ceases to be `0xdeadbeef`. The script does this and transfers `/dev/elliptic*` only if you put the file in `calibration/us_cal_v2`. The result of the experiment: SCP launches ultrasound (`mtk_scp_ultra_engine_state_set`), one “far” event occurs, there is no reaction to the hand.

Check: [sensor-check.sh](../device/rosemary/runtime/sensor-check.sh) `10`. The compass is calibrated with the figure eight only while this check or application is running.

### Vibration — [vibrator-bringup.sh](../device/rosemary/runtime/vibrator-bringup.sh)

`echo 1 > /sys/devices/platform/aw8622/load_wavefile_ctrl`, then HAL `/vendor/bin/hw/android.hardware.vibrator-service.mediatek`. The `hfd-service` service is assigned `HFD_VIBRATOR_IMPL=binder-aidl` and its own `gbinder.conf` with `ApiLevel = 31`.

### Touchscreen and screen - [hardware-boot.sh](../device/rosemary/runtime/hardware-boot.sh)

- Double tap wake up: `echo 1 > /sys/bus/i2c/devices/0-0038/fts_gesture_mode`.
- Turning off the panel: transfer to container `/dev/graphics/fb0` (`c 29:0`, `chown 1000:1003`, `660`).
- zram: `lz4`, 1 GB.

### Sleep - [autosleep.py](../device/rosemary/runtime/autosleep.py)

There is no `/sys/power/autosleep` in the kernel. The service writes `mem` to `/sys/power/state` after 30 s with no reason to be awake and uses `/sys/power/wakeup_count` to avoid losing the event. The `--on-usb` key allows sleeping with a cable (for testing). Battery consumption: [drain-log.py](../device/rosemary/runtime/drain-log.py) (measurement has not been carried out yet). Rechecking conditions after reading `wakeup_count` was added after the hardware sleep test and was checked only by unit tests.

### Bluetooth — [build-modules.sh](../device/rosemary/bluetooth/build-modules.sh), [bt-bringup.sh](../device/rosemary/runtime/bt-bringup.sh)

`CONFIG_BT` and `RFKILL` are disabled in the kernel. Modules are built separately (in Linux/WSL): `ecdh_generic rfkill bluetooth hci_vhci rfcomm bnep hidp`.

The build script expects in `$HOME/.cache/pocojban` (or `POCOJBAN_CACHE`) for three directories: `kernel-source-037` (kernel revision above), `kernel-build-037-linkcheck` (`.config`, matching the phone's `/proc/config.gz`, and `Module.symvers` of the same build), `config-003-20261118/clang-r416183b`.

```sh
sh device/rosemary/bluetooth/build-modules.sh out
```

Patch [no-sync-train.patch](../device/rosemary/bluetooth/no-sync-train.patch): the controller announces Synchronization Train, but responds with “Unknown HCI Command” and fails the initialization of `hci0`.

On the phone: `/dev/stpbt` (`chown 1002`), properties `persist.vendor.connsys.chipid=0x6785`, `vendor.connsys.driver.ready=yes`, `vendor.service.nvram_init=Ready`, HAL `android.hardware.bluetooth@1.1-service-mediatek` as uid 1002, then `bluebinder` and `bluetooth`. NV partitions are not mounted.

### GPS — [gps-bringup.sh](../device/rosemary/runtime/gps-bringup.sh)

`/dev/stpgps` (`chown 1021`), directory `/data/vendor/gps`, `/vendor/bin/mnld` and `android.hardware.gnss-service.mediatek` as uid 1021, then `lomiri-location-service`. Open air check: [gps-check.sh](../device/rosemary/runtime/gps-check.sh) `120` prints only the number of positions and accuracy, without coordinates.

### Camera and video - [media-bringup.sh](../device/rosemary/runtime/media-bringup.sh), [camera-bringup.sh](../device/rosemary/runtime/camera-bringup.sh)

Order: media, then camera.

- Camera, ISP, VCU and video codec nodes in a container; `/dev/ion` 666; host `/dev/binderfs/binder` - user `phablet`.
- Codecs: `omx`, `c2@1.2-mediatek-64b`, `mediaswcodec`, `vpud` (without `vpud` the hardware encoder returns EPERM). C2 sometimes crashes at startup, so `Restart=on-failure`.
- AppArmor labels for media-hub: [aa-label-service.py](../device/rosemary/runtime/aa-label-service.py) (there is no AppArmor mediation in D-Bus in the kernel).
- Microphone when recording: bind-mount the host and container FIFO `/dev/socket/micshm` together with `mount --bind`; 512 KB buffer (`F_SETPIPE_SZ` = 1031) is maintained by [micshm-buffer.py](../device/rosemary/runtime/micshm-buffer.py).
- Sound synchronization: the application writes to the channel from pressing record, and the service reads ~1,2 s later (`beginConfigureStreams`). In `logcat`, by the first video frame (`MPEG4Writer: Video media time stamp: 0`), the sound was already at 1,54 s. The same `micshm-buffer.py` uses `FIONREAD` to detect the first read from the full pipe and throws away the remainder (113–130 KB). Measurement of video/audio tracks: was 3,53/4,95 s, now 3,53/3,63 s.
- Camera: `mtkpower`, `camerahalserver`, `minimediaservice`, `camera_service`.
- The first shot after turning on without TEE freezes: the kernel in `m4u_sec_init` is waiting for a protected environment (`teec_initialize_context` crashed after ~11,5 s, and the camera guard kills HAL on the 10th). It can be treated by running TEE, and not by taking a test shot: [tee-bringup.sh](../device/rosemary/runtime/tee-bringup.sh).

### TEE (Microtrust beanpod) — [tee-bringup.sh](../device/rosemary/runtime/tee-bringup.sh)

- Devices in the container: `/dev/isee_tee0`, `teei_client`, `teei_config`, `teei_fp`, `tz_vfs`, `ut_keymaster` (owner `system`). The RPMB node is not given.
- Directories `/data/vendor/thh/*` as in the standard `microtrust.rc`; `/data` container is in memory, so the TEE storage is empty after reboot.
- `/vendor/bin/teei_daemon` as `system` with the same `-r`/`-t` arguments as in `microtrust.rc`.
- Check: in `dmesg` the line `TEEI BOOT Stage1 Completed`; after a reboot, the first snapshot of `camera-check.sh photo` is saved. One verified persistent boot; fingerprint and keymaster were not verified.

#### Running TEE from a boot image (tested 29.11.2026)

- In `ramdisk` there is a copy of the container limiter (heredoc in `scripts/halium`, mounted on top of `/usr/libexec/pocojban-first-ui`). [tee-guard.inc](../device/rosemary/runtime/tee-guard.inc) is inserted into it before `def prepare():`, before `load_profile()` inside `prepare` the line `rules = add_tee(rules, sources)`, and before `state = json.dumps(...)` the line `policy += tee_policy(sources)`. The kernel, DTB and image header do not change.
- Partition `boot_a` here is 64 MiB (`0x4000000`), the entire image is written; the tail after the short image is taken from the exact stock firmware (at byte 34 054 144 is the embedded `vbmeta` of this firmware version). On another stock firmware the offsets are different.
- Flash: `adb shell sudo reboot bootloader`, check `fastboot getvar current-slot` / `unlocked`, `fastboot flash boot_a <image>`, `fastboot reboot`. Rollback: enter fastboot (volume down + power) and write the previous image using the same command.
- Pitfalls: the container's `ueventd` does not create TEE nodes, a list of allowed devices alone is not enough. The image itself makes them the second `lxc.hook.mount` (`sh /run/pocojban-tee-nodes.sh`, added to the connected `devices.conf`; `/run` is mounted by `noexec`, therefore through `sh`; the hook always exits with 0, so as not to disrupt the launch of the container). You cannot restart `teei_daemon` after loading TEE: it freezes in `stopping`, the camera does not work.
- **Attention: the image with this hook has been removed.** After two successful boots, there were two spontaneous resets and the video recording froze; the reason has not been found, a connection has not been proven. Do not repeat this step as a ready-made solution. Two successful boots: `TEEI BOOT Stage1 Completed` at 26–28 seconds, even before `tee-bringup.sh`, the first snapshot is saved. There is no time gain compared to running the script (camera 65–67 s); this is the basis for migrating the following services to `init`. The image build script depends on a private build chain and is not published.

Check: [camera-check.sh](../device/rosemary/runtime/camera-check.sh) `photo` or `video 1280x720 3` (camera is selected `PJ_CAMERA=N`; files are deleted). Track lengths: [mp4-tracks.py](../device/rosemary/runtime/mp4-tracks.py). Not resolved: the picture starts ~1,2 s after pressing; synchrony by ear has not been verified; The wide angle lens does not work.

### Flashlight - [torch-bridge.py](../device/rosemary/runtime/torch-bridge.py), [torch-bringup.sh](../device/rosemary/runtime/torch-bringup.sh)

Only ioctl `/dev/flashlight` (magic `'S'`) works: `SET_DRIVER` 30, `SET_TIMEOUT` 100, `SET_DUTY` 110, `SET_ONOFF` 115; argument - three `int` (`1, ct, value`), required for both `ct` 1 and 2; flashlight level 6. The Ubuntu indicator has its own `deviceinfo` with the path to the FIFO.

### Battery - [fuelgauged-service.sh](../device/rosemary/runtime/fuelgauged-service.sh)

Standard `/vendor/bin/fuelgauged` as uid 1000. Instead of section `nvcfg` - `tmpfs` to `/mnt/vendor/nvcfg`; the `fg/old_fg_data` status file is copied to the host disk. The real NV partition is not mounted.

### Apps from the store - [apps-bringup.sh](../device/rosemary/runtime/apps-bringup.sh)

Symptom: Compass, GPSTool and Calculator do not show the first frame. Found via `strace` (`recvmsg` only): A restricted application has messages with buffer handles arriving with `MSG_CTRUNC`. The second gralloc descriptor is `/dev/ashmem`, which is not in the profile.

Solution: a file with the line `/dev/ashmem rw,` was added to the copy of `/usr/share/apparmor/hardware/graphics.d`, the copy was mounted on top, the click profiles were reloaded `apparmor_parser -r --skip-cache`. **This expands the sandbox of all applications** - decide wisely.

### Modem (GSM) - [modem-bringup.sh](../device/rosemary/runtime/modem-bringup.sh)

Launched from `hardware-boot.sh` at boot, or manually (`sudo sh modem-bringup.sh [files|md|ril]`). The modem writes to `nvdata` and `protect1/2`, where the IMEI is located, so it is not given real partitions: they are write-protected (`blockdev --getro` = 1, otherwise the script refuses to work), are not mounted, and there are no block devices in the container. Everything written by the modem is lost on reboot. **Make a backup of your factory partitions before any testing.**

1. The partition is read with `dd` into an image in `/run`, the image is mounted by `ro,noload`, the files are transferred with `tar` to `tmpfs` inside the container (`/mnt/vendor/nvdata`, `protect_f`, `protect_s`), the image is deleted.
2. The copies are assigned a group `1000` and `g+rwX`: `lxc-attach` gives the process only one group, and the files belong to either `system` or `radio`. Without this `assert` in `nvram_drval_fat.c`, line 940.
3. `otp`, `md1img_a`, `para` are placed as regular files in `/dev/block/<real device name, for example sdcNN>` with links `/dev/block/by-name/*`: the OTP library takes the name of the link target and looks for it in `/sys/block`.
4. Nodes `/dev/ccci*`, `/dev/ttyC*` are allowed in the container cgroup.
5. `setprop ro.miui.build.region global` (on this firmware `ro.product.mod_device=rosemary_p_global`): the modem asks for this MIUI property and without it crashes from `assert` to `custom_nvram_sec.c`, line 1634. For other regions the value will be different.
6. Launch: `nvram_daemon`, HAL `nvram@1.1`, `ccci_mdinit 0`, `ccci_rpcd 0`; readiness is `md1:4` to `/sys/kernel/ccci/boot`, checked again after 10 s.
7. Directory `/dev/radio` (on Android it is created by init), then `gsm0710muxd -s /dev/ttyC0 -f 512 -n 8 -m basic` and `mtkfusionrild -l libmtk-ril.so`.
8. `ofono`: Ubuntu Touch uses the old `ril` plugin by default. Need `ofono-binder-plugin` (with `mtk` extension): drop-in to `/run/systemd/system/ofono.service.d` and `binder.conf` with `ExpectSlots = slot1,slot2`, overlaid on `/etc/ofono` in namespace PID 1 (`nsenter -t 1 -m`).

Tested after a clean reboot: two modems in `ofono`, IMEI is read (checksum matches), network search finds operators, seven factory partitions have not changed. With a live SIM, the phone registers itself in the network after a reboot (at first 3G was observed, later LTE). Outgoing and incoming calls are processed; on the first two calls after loading, PulseAudio dropped when switching the card to `voicecall` (the reason has not yet been found). The conversation audio was silent at first, and PulseAudio crashed on the first calls: the MediaTek driver opens `Hostless_Speech` with `stop_threshold = -1`, and the 64-bit `libtinyalsa` passes 4294967295 to the kernel, and `START` returns `EPIPE`. Correction: [patch-tinyalsa.py](../device/rosemary/runtime/patch-tinyalsa.py) changes one instruction in `pcm_open` (`ldr w8` to `ldrsw x8`, offset `0x7a74`, SHA256 of original `/android/apex/com.android.vndk.v31/lib64/libtinyalsa.so`: `7c02ced6ec2be32061587e78aec019285925c3e288554623b04fdc02478cf730`); a copy is superimposed from the script directory (`/run` mounted with `noexec`). After this, the interlocutor can be heard.

The speakerphone was silent separately: in `audio_device.xml`, the `MD1_TO_CAPTURE6` path feeds the `DL4` DAC (sound processed on the processor side), and this processing produces no sound here. [patch-audio-device.py](../device/rosemary/runtime/patch-audio-device.py) gives this path a direct `ADDA_DL_CHx PCM_2_CAP_CH1` connection, like the earpiece. There is no processing of the speaker and echo cancellation reference signal. The mobile Internet did not require any separate actions: `ofono` connects itself, `NetworkManager` brings up the `internet` context (`ccmni0` interface); When Wi-Fi is turned off, pages open via LTE, and after a reboot too. SMS are sent and received. **Not verified** MMS, speed and tethering.

The Messages application (`lomiri-messaging-app` 2.0.1) crashed within a second of launch: Qt dereferences a null pointer while `BottomEdge` pre-builds `Messages.qml`. Fix in [apps-bringup.sh](../device/rosemary/runtime/apps-bringup.sh): a copy of `/usr/share/lomiri-messaging-app/MessagingBottomEdge.qml` with `preloadContent: false` is superimposed via bind mount.

Signal strength: the phone was registered, but the panel showed “no signal”, and the radio log showed `getSignalStrengthResponse_1_2: Invalid response`. `libmtk-ril` transfers a structure of 108 bytes, and `/vendor/lib64/librilfusion.so` transfers 108 bytes only to radio 1.4 and 1.6 clients (branch 1.2 is waiting for 84). Fix without patches: `radioInterface = 1.4` in both `binder.conf` slots. `ofono-binder-plugin` calculates percentages using a hardwired table (LTE RSRP: −115 dBm is 1%, −85 dBm is 100%), so with poor reception the scale is almost empty.

### Boot and USB

Startup order in [hardware-boot.sh](../device/rosemary/runtime/hardware-boot.sh): Modem, Apps, Vibration, Bluetooth, GPS, Sensors and Flashlight are raised at the same time immediately after the Android container (Flashlight after the session appears); “sound → video → camera” go in order: next to the sound, restarting the `media-hub` delayed PulseAudio by 90 s and the camera services crashed. Bluetooth awaits the arrival of `/dev/stpbt`. TEE starts with them; The camera waits for it, there is no more test shot. Measured on three reboots: Bluetooth 41–43 s, sound 49–52 s, modem 58–62 s, all hardware 91–97 s with a test shot (was 205 s) and ~65 s after replacing it with TEE (one boot).

- [kmsg-keep.py](../device/rosemary/runtime/kmsg-keep.py): writes the kernel log to disk as work progresses (one file per boot, no more than 8 MB, six boots, line `alive` once every 10 s). Needed because `journald` is here with `ReadKMsg=no`, and `pstore` was empty after a hard reset. The journal may contain identifiers: do not publish.
- [boot-trim.sh](../device/rosemary/runtime/boot-trim.sh) `apply|undo`: masks `biometryd` and `serial-getty@ttyS0`, defers Bluetooth and location until their HAL is ready.
- [early-adb.sh](../device/rosemary/runtime/early-adb.sh): ADB at about 26 seconds (needs base layer helper).
- [adb-replug.sh](../device/rosemary/runtime/adb-replug.sh): after reconnecting the cable, disconnects the UDC, restarts `adbd`, and connects back.
- [core-backtrace.py](../device/rosemary/runtime/core-backtrace.py): stack of the crashed thread from the core file without gdb - this is how `libmisound` was found.

## Installing the add-on

The easiest way is to use the installer: `python tools/install.py check`, then `install` ([getting started ](GETTING-STARTED.md)). Below are the same steps manually.

From your computer, from the root of the repository (select the serial number yourself if there are several devices):

```sh
adb push device/rosemary/runtime /tmp/pj-runtime
```

On the phone as root:

```sh
base=/userdata/system-data
install -d $base/pocojban-hardware $base/pocojban-early-adb $base/pocojban-fuelgauge $base/pocojban-bluetooth/modules
cd /tmp/pj-runtime
install -m 755 *.sh *.py $base/pocojban-hardware/
install -m 644 media-hub-aa-label.conf pocojban-aa-label.service $base/pocojban-hardware/
install -m 755 early-adb.sh adb-replug.sh $base/pocojban-early-adb/
install -m 755 fuelgauged-service.sh $base/pocojban-fuelgauge/
install -m 644 pocojban-hardware.service pocojban-early-adb.service pocojban-adb-replug.service pocojban-fuelgauge.service /etc/systemd/system/
# Place Bluetooth modules from your own build in $base/pocojban-bluetooth/modules/
sh $base/pocojban-hardware/boot-trim.sh apply
systemctl daemon-reload
systemctl enable --now pocojban-hardware pocojban-adb-replug pocojban-fuelgauge pocojban-early-adb
touch $base/pocojban-early-adb/armed
```

`pocojban-aa-label.service` is a user service; `media-bringup.sh` installs it.

Check (the entire bring-up finishes approximately 170 seconds after switching on):

```sh
journalctl -b -u pocojban-hardware -o cat | grep -E "_rc=|ready|failed"
```

`bt_rc=0 gps_rc=0 media_rc=0 camera_rc=0 torch_rc=0 vibrator_rc=0 apps_rc=0 autosleep_rc=0` and `sensors_rc=0 audio_rc=0` are expected.

Rollback:

```sh
systemctl disable pocojban-hardware pocojban-adb-replug pocojban-fuelgauge pocojban-early-adb
sh /userdata/system-data/pocojban-hardware/boot-trim.sh undo
reboot
```

A reboot removes all mounts, node permissions, and AppArmor edits. The `/userdata/system-data/pocojban-*` directories and `phablet` user settings remain on the disk: `~/.config/systemd/user/media-hub.service.d/`, `pocojban-aa-label.service`, `~/.config/pocojban-deviceinfo/`, `ayatana-indicator-power.service.d/pocojban-torch.conf`.

This installation sequence is written according to the location of the files on the work phone; **clean installation from scratch has not been tested against it**.
