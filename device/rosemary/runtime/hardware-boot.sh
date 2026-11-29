#!/bin/sh
# Boot-time bring-up of sensors and audio on rosemary (root).
set -u
export LC_ALL=C
home=${0%/*}
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android

wait_for() { # LABEL COMMAND: up to 10 minutes
    n=0
    until eval "$2" >/dev/null 2>&1; do
        n=$((n + 1)); [ "$n" -lt 120 ] || { echo "$1-not-ready"; exit 1; }
        sleep 5
    done
    echo "$1-ready"
}

# no suspend while the hardware is being brought up (this unit may be retried)
systemctl stop pj-autosleep 2>/dev/null

# Keep the kernel log on disk: after a reset nothing else says why (kmsg-keep.py).
systemctl is-active -q pj-kmsg ||
    systemd-run -q --unit=pj-kmsg --collect -p Restart=on-failure python3 -B -u "$home/kmsg-keep.py" "$home/kmsg" ||
    echo kmsg-failed

# Nothing configures zram here (zram-touch.service skips an unsized device).
if [ "$(cat /sys/block/zram0/disksize)" = 0 ]; then
    echo lz4 > /sys/block/zram0/comp_algorithm
    echo 1G > /sys/block/zram0/disksize && mkswap /dev/zram0 >/dev/null && swapon /dev/zram0 || echo zram-failed
fi

wait_for android '[ "$(lxc-info -n android -sH)" = RUNNING ] && [ -w '"$cg"'/devices.allow ] &&
    inandroid "pidof hwservicemanager && [ -f /linkerconfig/ld.config.txt ]"'
# Without fb0 the composer cannot power the panel off: "screen off" only dimmed
# the backlight and the display kept its wakelock.
echo "c 29:0 rwm" > $cg/devices.allow && echo "c 29:0 rwm" > $cg/init/devices.allow &&
    inandroid 'mkdir -p /dev/graphics; chmod 755 /dev/graphics; [ -e /dev/graphics/fb0 ] || mknod /dev/graphics/fb0 c 29 0
        chown 1000:1003 /dev/graphics/fb0; chmod 660 /dev/graphics/fb0' || echo fb0-failed
# Double tap to wake: the touch driver sends KEY_WAKEUP, the system handles it.
echo 1 > /sys/bus/i2c/devices/0-0038/fts_gesture_mode || echo tap-to-wake-failed
# Unused by Ubuntu Touch; they cannot open /dev/binder and crash every few seconds.
inandroid 'stop gpu; stop credstore'
run() { sh "$home/$1-bringup.sh" </dev/null; echo "$1_rc=$? at $(cut -d. -f1 /proc/uptime)s"; }
# Side by side: none of these waits for the user session or for each other, so a
# slow one no longer delays the rest. The modem is on copies of the NV partitions
# and refuses to start if a real one is writable (owner, 2026-11-29).
run modem &
run apps &
run vibrator &
run bt &
run gps &
run tee &
tee_job=$!
sh "$home/sensors-bringup.sh" </dev/null &
sensors_job=$!
wait_for session '[ -S /run/user/32011/bus ] && [ -c /dev/snd/controlC0 ] &&
    su phablet -s /bin/sh -c "XDG_RUNTIME_DIR=/run/user/32011 systemctl --user is-active pulseaudio.socket" </dev/null'
sleep 5
run torch &
# In order, not side by side: next to audio-bringup the media-hub restart blocked
# PulseAudio for 90 s and the camera services fell over (seen 2026-11-29).
sh "$home/audio-bringup.sh" </dev/null; audio=$?; echo "audio_rc=$audio at $(cut -d. -f1 /proc/uptime)s"
run media
# The first photo after power-on needs the TEE; without it the camera HAL hangs
# and is killed (measured 2026-11-29).
wait $tee_job
run camera
wait $sensors_job; sensors=$?
wait # all of the above before autosleep may suspend the phone
systemctl reset-failed pj-autosleep 2>/dev/null
systemd-run -q --unit=pj-autosleep --collect python3 -u "$home/autosleep.py"; echo "autosleep_rc=$?"
echo "sensors_rc=$sensors audio_rc=$audio"
[ "$sensors" = 0 ] && [ "$audio" = 0 ]
