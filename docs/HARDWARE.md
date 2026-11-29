**English** · [Русский](ru/HARDWARE.md)

# Hardware bring-up

Snapshot: **28.11.2026**, one test POCO M5s `2207117BPG`. This describes the solutions and their reasons. Commands, component models, offsets, and the scripts themselves are in the [“how it works” guide](HOWTO-HARDWARE.md); it is not a ready-made installer.

## General principle

Proprietary drivers exist only as Android services from the vendor partition. They run in a container (LXC), and Ubuntu accesses them through compatibility layers. Typical reasons a vendor service does not work immediately:

- the device node is absent from the container or is not allowed by the access policy;
- the process has the wrong user or group (for example, no access to binder);
- the service is waiting for an Android property that nothing sets here;
- part of `/sys` or `/data` in the container is read-only or absent.

Everything described below is applied after boot, without reflashing: separate services and scripts.

## Audio

**What got in the way:** the container had no audio devices, the audio service did not start, and user processes could not open the required nodes; the manufacturer's audio processing library crashed due to memory corruption; the outputs were not connected to the DAC, and the bottom speaker is powered by a separate channel.

**What was done:** nodes were passed into the container, the crashing library was replaced with different processing from the same vendor, and routes are enabled by a script at boot.

**Result:** both speakers and microphone capture were confirmed by measurement; the owner heard video audio. **Crackling** turned out not to be hardware: it was absent under Android. Ubuntu Touch played through small-buffer outputs, while the large-buffer output (deep buffer, used by Android for music and video) was disabled when PulseAudio started. Microphone measurement: 11–42 dropouts in 3 seconds on the old outputs, none on deep buffer. The audio module now loads directly, deep buffer is selected by default, and the owner confirmed it by listening. Increasing CPU frequency only reduced the crackling and was removed. Programs that select an old output themselves may click.

**Calls:** work both on the earpiece and on speakerphone. **Not tested:** headset. Speaker processing differs from stock.

## Sensors

The sensor service could not write settings: `/sys` in the container was read-only. Only the required branch was made writable. Auto-rotation was confirmed by the owner;

The compass showed zero for another reason: the service opens `maglibinfo` for reading and writing, but it was read-only, so the calibration library did not load. The file was assigned to the sensor service.

**Light** sent no readings because the service opens calibration files for reading and writing, while some were write-only. After permissions were granted, the sensor responds to a hand.

**Vibration** could not be felt because the wrong driver was used: the actual motor is an Awinic aw8622. The stock MediaTek vibrator HAL is started, and the Ubuntu feedback service is configured to talk to it using the Android 12 protocol. The owner feels all pulses.

**Compass** calibration by a figure eight works only while an app reads it; afterward the field reaches a normal terrestrial value and the needle follows rotation. Comparison with a second phone differed by 38–74°, so accuracy is unconfirmed.

**Factory calibration.** After a separate encrypted backup of the factory partitions, accelerometer, gyroscope, light, compass, and ultrasonic sensor calibrations were taken from it. They are supplied in memory at boot; the partitions themselves are not mounted. Whether light and compass became more accurate has not been tested.

**Unresolved:** proximity is ultrasonic here. With factory calibration, the audio service starts ultrasound, the sensor responds “far” once and does not react to a hand, so it is disabled. Volume and power buttons work.

## Battery

The kernel reported an unknown percentage (`-1`) because the stock MediaTek daemon was not starting. The protocol was first studied on an isolated test rig, then the daemon was set up as a service; the percentage appeared and persisted after reboot. The value is not supplied manually. The phone charges from a wall adapter over USB Power Delivery at about 9 W; fast mode did not activate. The battery discharges slowly over computer USB. **Not tested:** percentage accuracy and idle drain.

## Bluetooth

**What got in the way:** the kernel was built without Bluetooth and rfkill support.

**What was done:** the required modules were built from the matching kernel tree and loaded at runtime; the boot partition is unchanged. Chain: Bluetooth vendor service → `bluebinder` → virtual HCI → BlueZ. The service also needs a binder group and several Android properties. The controller rejects one optional initialization command, so the kernel module does not send it.

**Result:** the adapter comes up at boot, pairing and audio to headphones are confirmed. **Not tested:** headset microphone, reconnection after reboot, file transfer.

## GPS

Working path: Ubuntu location service → Android GNSS HAL → MediaTek daemon → receiver device. The old test tool takes a different path and proves nothing.

**Result:** the chain starts at boot. On an open terrace the app received positions with a stated accuracy of 2–4 m, and the owner observed that the map located the house; there was no fix indoors. Time to first fix, satellite count, and navigation in motion have not been measured: receiver debug lines in the log do not reflect an actual fix. Calibration data from NVRAM is not connected, so reception may be worse than stock. The daemon downloads MediaTek assistance data over the network itself.

## Camera

**What got in the way:** camera nodes were not passed into the container; the vendor camera service waited indefinitely for the MediaTek power profile service; applications lacked binder access.

**What was done:** nodes were passed into the container, the power profile service, camera HAL, and Android camera service for Ubuntu applications are started; binder access is granted to the phone user (in stock Android it is open to everyone).

**Result:** the HAL sees five sensors and the flash; photos from the main and front cameras (with and without flash) were confirmed by the owner. The first photo after power-on hung and crashed the camera service: it needs the trusted execution environment (TEE). The TEE is now started at boot. Another lens (probably macro or depth) takes pictures in self-test. The wide-angle lens does not work: its distortion correction needs the GPU, and the Mali driver does not accept a process from the container; this can only be fixed in the kernel.

**Cost of the power profile service:** it occupied an entire CPU core. Its thread asks a mechanism absent from this kernel for the frame rate and immediately asks again. A copy of the library with two changed instructions is substituted in container memory, and the thread sleeps.

## Video

There were several obstacles, each hiding the next:

- the Ubuntu multimedia service did not start until the Android codecs were running; it also needs AppArmor labels that this kernel does not pass over D-Bus (a small separate service supplies them);
- the app writes microphone audio to a named pipe, and the Android recording service reads a pipe with the same name inside the container. These were two different pipes, and both sides waited forever;
- the recording service waited indefinitely for the Android AudioFlinger service, which Ubuntu Touch lacks. A copy of the library is substituted in memory where this function immediately answers “no” (the same technique as in [Halium for version 11](https://github.com/Halium/hybris-patches/pull/84));
- the hardware encoder needs the video processor firmware service `vpud`;
- if recording starts slowly, the app stops writing audio after a second, and the “stop” button hangs. A 512 KB pipe buffer helped.

- audio lagged behind the picture by about 1,4 seconds: after record is pressed, the camera reconfigures streams for over a second while the microphone is already writing to the pipe, and the accumulated data went into the beginning of the clip. The accumulated data is now discarded when the recording service starts reading.

**Result:** the owner recorded several clips in succession with sound. After the lag fix the tracks match in length (difference 0,1 s); this has not yet been checked by ear. **Unresolved:** the picture starts ~1,2 s after pressing record; a very long delay can still hang stopping.

## Flashlight

The indicator in the pull-down menu can only write a value to a file or use the newer camera interface, while the driver's files in `/sys` accept values but do not light the LED. The working path is the same as the camera's: `/dev/flashlight`, and the driver acts only after a command to both LED channels. The indicator writes to a named pipe, and a small service translates this into driver commands.

**Result:** the owner confirmed switching on and off from the pull-down menu.

## Sleep and display

With the screen “off”, only the backlight went out: the Android display service turns off the panel through `/dev/graphics/fb0`, and that device was absent from the container. After it was passed in, the panel actually sleeps.

The phone itself did not sleep because the Ubuntu Touch power service expects `/sys/power/autosleep` from the kernel, which is absent here. A small service puts the phone to sleep when the screen has been off for 30 seconds, there is no charging or USB, no audio is playing, and nothing requests it stay awake.

**Result:** without a cable the phone slept and woke, and Wi-Fi, camera, and sensors work afterward. **Not tested:** battery drain over hours, audio and notifications around sleep. The power button wakes it from sleep. Double tap wakes the screen: gesture mode is enabled in the touchscreen driver (there is no settings switch); it also wakes the sleeping phone, as seen in the kernel log.

## Store applications

Compass, GPSTool, and calculator started but showed nothing. A confined application receives frame memory through two descriptors, and on this phone the second points to `/dev/ashmem`. The AppArmor sandbox allowed this device only to applications with camera, audio, or video access, so the kernel delivered one descriptor, and the window system discarded the frame and waited forever.

**What was done:** one line allowing `/dev/ashmem` was added in the standard location for device-specific rules. This broadens the sandbox of all applications; the same permission is normally present for applications with camera and audio access. After reboot all three applications receive buffers; the owner confirmed that they open.

## Boot and USB

- Boot did not complete: several services for hardware not yet brought up restarted indefinitely. They are disabled or deferred until their vendor component is ready.
- USB ADB came up after about four minutes due to fixed delays in the diagnostic boot image. A separate service brings it up at about 26 seconds.
- After reconnecting the cable ADB remained “offline”. A service was added to restart it. Tested by actually reconnecting: the connection returned on its own.

## What we do not touch

NV partitions containing IMEI and calibrations, the preloader, and the bootloader lock state. Mobile service needs to write to NVRAM storage, so the modem runs on in-memory copies of these partitions: the partitions themselves stay read-only, and what the modem writes itself is lost at reboot (calls, SMS and data still work).

## Cost of the solutions

Some fixes broaden access within the system (audio devices, individual sensor nodes, system properties). This is accepted for a personal research phone; permissions need review before release to others. Tests were performed on a test boot image with elevated diagnostic privileges; this is not a state for everyday use.
