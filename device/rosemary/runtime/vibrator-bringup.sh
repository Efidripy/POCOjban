#!/bin/sh
# Vibration (root): the motor is an Awinic aw8622, not the "vibrator" LED node.
# Start MediaTek's vibrator HAL for it and point hfd-service at that HAL.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
d=/sys/devices/platform/aw8622
hal=/vendor/bin/hw/android.hardware.vibrator-service.mediatek

for f in activate duration index hwen load_wavefile_ctrl; do chown 1000:1000 $d/$f || exit 1; done
inandroid "grep -q ' $d sysfs rw' /proc/mounts || { mount -o bind $d $d && mount -o remount,rw,bind $d; }" || exit 1
echo 1 > $d/load_wavefile_ctrl || exit 1  # waveforms from /vendor/firmware

systemctl stop pj-vibhal 2>/dev/null; pkill -f "^$hal" 2>/dev/null; sleep 1
systemctl reset-failed pj-vibhal 2>/dev/null
systemd-run -q --unit=pj-vibhal --collect lxc-attach -n android --clear-env -u 1000 -g 1000 -- $hal || exit 1
n=0
until inandroid 'service list | grep -q "android.hardware.vibrator.IVibrator/default"'; do
    n=$((n + 1)); [ "$n" -lt 6 ] || { echo vibrator-not-registered; exit 1; }
    sleep 3
done

# hfd must talk the Android 12 binder protocol; give that setting to it alone.
printf '[General]\nApiLevel = 31\n' > /run/pj-gbinder.conf && chmod 644 /run/pj-gbinder.conf
mkdir -p /run/systemd/system/hfd-service.service.d
printf '[Service]\nEnvironment=HFD_VIBRATOR_IMPL=binder-aidl\nBindReadOnlyPaths=/run/pj-gbinder.conf:/etc/gbinder.conf\n' \
    > /run/systemd/system/hfd-service.service.d/pocojban-vibrator.conf
systemctl daemon-reload
timeout 30 systemctl restart hfd-service || exit 1
echo vibrator-ready
