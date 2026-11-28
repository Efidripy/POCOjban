#!/bin/sh
# Runtime camera bring-up for rosemary (root): start the vendor camera HAL and
# the Android camera services. Needs media-bringup.sh (nodes, codecs) first.
# No NV partition is mounted.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
hal=/vendor/bin/hw/camerahalserver

# The camera HAL blocks on open until MediaTek's power service exists.
# As system, not root: it can then change few of the CPU settings it asks for.
power=/vendor/bin/hw/vendor.mediatek.hardware.mtkpower@1.0-service
systemctl stop pj-mtkpower 2>/dev/null; pkill -f "^$power" 2>/dev/null
systemctl reset-failed pj-mtkpower 2>/dev/null
# Without this its scenario thread spins on one core (patch-powerhal.py). The copy
# is mounted inside the container only; an unknown library is left unpatched.
lib=/vendor/lib64/libpowerhal.so
copy=/dev/pj-libpowerhal.so
inandroid "umount $lib 2>/dev/null"
python3 "$(dirname "$0")/patch-powerhal.py" /android$lib /run/pocojban-libpowerhal.so &&
    inandroid "cat > $copy && chmod 644 $copy && chcon u:object_r:vendor_file:s0 $copy 2>/dev/null; mount -o bind $copy $lib"         < /run/pocojban-libpowerhal.so || echo powerhal-not-patched
systemd-run --unit=pj-mtkpower --collect lxc-attach -n android --clear-env -u 1000 -g 1000 -- $power || exit 1

systemctl stop pj-camhal 2>/dev/null; pkill -f "^$hal" 2>/dev/null; sleep 1
systemctl reset-failed pj-camhal 2>/dev/null
# uid cameraserver, gid system (needed for /dev/binder)
systemd-run --unit=pj-camhal --collect lxc-attach -n android --clear-env -u 1047 -g 1000 -- $hal || exit 1
n=0
until inandroid 'lshal 2>/dev/null | grep -q "Y android.hardware.camera.provider@2.6::ICameraProvider/internal/0"'; do
    n=$((n + 1)); [ "$n" -lt 6 ] || { echo camera-provider-not-registered; exit 1; }
    sleep 3
done
echo camera-provider-ready

# media.camera for Ubuntu apps
for u in minimedia:minimediaservice camsvc:camera_service; do
    systemctl stop pj-${u%%:*} 2>/dev/null; pkill -f "^/system/bin/${u#*:}" 2>/dev/null
    systemctl reset-failed pj-${u%%:*} 2>/dev/null
    systemd-run --unit=pj-${u%%:*} --collect lxc-attach -n android --clear-env -u 1013 -g 1000 -- /system/bin/${u#*:} || exit 1
done
n=0
until inandroid 'service list | grep -q "media.camera:"'; do
    n=$((n + 1)); [ "$n" -lt 6 ] || { echo media-camera-not-registered; exit 1; }
    sleep 3
done
echo camera-ready

# media-hub registers the video recorder observer; restart it if it came up early.
if ! inandroid 'service list | grep -q IMediaRecorderObserver'; then
    pkill -9 -f gst-plugin-scanner
    su phablet -s /bin/sh -c 'export XDG_RUNTIME_DIR=/run/user/32011; systemctl --user reset-failed media-hub; timeout 60 systemctl --user restart media-hub' </dev/null
    sleep 5
fi
if inandroid 'service list | grep -q IMediaRecorderObserver'; then echo recorder-ready; else echo recorder-not-registered; exit 1; fi
