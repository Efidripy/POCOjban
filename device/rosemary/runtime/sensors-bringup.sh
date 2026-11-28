#!/bin/sh
# Runtime sensor HAL start for rosemary (root). Undone by a reboot; pocojban-hardware.service reapplies it.
# Auto-rotation confirmed by the owner, see SENSORS-SURVEY-448.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
hal=/vendor/bin/hw/android.hardware.sensors@2.0-service.multihal-mediatek
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android
# The HAL runs as an Android user and registers with no sensors at all unless it can
# read the linker config and the property files.
chmod 644 /android/linkerconfig/ld.config.txt
chmod 444 /run/pocojban-probe/property-source/properties/*
# /dev/elliptic* (ultrasound proximity) is left out on purpose: it did not follow
# a hand and stayed "near", which can blank the screen.
for n in /dev/sensorlist /dev/m_*_misc /dev/hwmsensor /dev/hf_manager; do
    [ -c "$n" ] || continue
    ma=$((0x$(stat -c %t "$n"))) mi=$((0x$(stat -c %T "$n")))
    echo "c $ma:$mi rwm" > $cg/devices.allow && echo "c $ma:$mi rwm" > $cg/init/devices.allow || exit 1
    inandroid "[ -e $n ] || mknod $n c $ma $mi; chown 1000:1000 $n; chmod 660 $n" || exit 1
done
find -L /sys/class/sensor -maxdepth 2 -type f 2>/dev/null |
    grep -E '(active|batch|flush|[Cc]ali|enablenodata)$' | while read -r f; do chown 1000:1000 "$f"; done
# The HAL opens calibration nodes read-write; the write-only ones (light, proximity)
# made it skip the setup and the light sensor never reported anything.
for f in /sys/class/sensor/*/*[Cc]ali; do chmod u+rw "$f"; done
# The compass: the HAL opens maglibinfo read-write to learn which calibration
# library to load, and the node is read-only by default (compass then reads 0).
f=/sys/class/sensor/m_mag_misc/maglibinfo
[ -e $f ] && chown 1000:1000 $f && chmod 644 $f
# /sys is read-only in the container; the HAL must write the sensor attributes
# (accactive, accbatch), so only those directories become writable there.
for l in /sys/class/sensor/m_*_misc; do
    d=$(readlink -f "$l")
    inandroid "grep -q ' $d sysfs rw' /proc/mounts || { mount -o bind $d $d && mount -o remount,rw,bind $d; }" || exit 1
done
# An empty HAL holds no /dev/m_* node and sensorfwd cannot create any sensor, while
# both units still look active. Check and retry.
try=0
while :; do
    systemctl stop pj-sensorhal 2>/dev/null; pkill -f "^$hal" 2>/dev/null; sleep 1
    systemd-run --unit=pj-sensorhal --collect lxc-attach -n android --clear-env -u 1000 -g 1000 -- $hal || exit 1
    sleep 10
    pid=$(pgrep -f "^$hal" | head -n 1)
    [ -n "$pid" ] && ls -l "/proc/$pid/fd" | grep -q '/dev/m_' && break
    try=$((try + 1)); [ "$try" -lt 3 ] || { echo sensor-hal-empty; exit 1; }
    echo "sensor-hal-empty, retry $try"; sleep 15
done
systemctl reset-failed sensorfwd 2>/dev/null
timeout 25 systemctl restart sensorfwd
systemctl is-active pj-sensorhal sensorfwd
