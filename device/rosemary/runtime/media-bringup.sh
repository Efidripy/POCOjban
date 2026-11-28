#!/bin/sh
# Runtime media bring-up for rosemary (root): pass the camera and codec nodes
# into the Android container and start the codec services. Without them
# media-hub never finishes starting; also the pieces video recording needs.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android

for n in kd_camera_hw seninf camera-isp camera-dip camera-dpe camera-fdvt camera-mfb camera-owe \
         camera-rsc camera-wpe CAM_CAL_DRV ccu vcu vpu MAINAF MAIN2AF flashlight mtk_cmdq \
         mdp_sync mtk_disp_mgr MTK_SMI video0 video1; do
    [ -c /dev/$n ] || continue
    set -- $(stat -c '%t %T' /dev/$n)
    maj=$((0x$1)) min=$((0x$2))
    echo "c $maj:$min rwm" > $cg/devices.allow && echo "c $maj:$min rwm" > $cg/init/devices.allow || exit 1
    # services run without supplementary groups: camera HAL as owner (1047),
    # codec services through gid system
    inandroid "[ -e /dev/$n ] || mknod /dev/$n c $maj $min; chown 1047:1000 /dev/$n; chmod 660 /dev/$n" || exit 1
done
inandroid 'chmod 666 /dev/ion' || exit 1   # as stock ueventd.rc does

# media-hub aborts without client AppArmor labels (see aa-label-service.py).
# User units persist on userdata, so media-hub finds them early on later boots.
su phablet -s /bin/sh -c 'd=$HOME/.config/systemd/user; mkdir -p "$d/media-hub.service.d" &&
    cp "$1/pocojban-aa-label.service" "$d/" &&
    cp "$1/media-hub-aa-label.conf" "$d/media-hub.service.d/pocojban-aa-label.conf" &&
    XDG_RUNTIME_DIR=/run/user/32011 systemctl --user daemon-reload' sh "${0%/*}" </dev/null || echo aa-label-install-failed

# Ubuntu apps and media-hub open /dev/binder as the phone user.
chown phablet /dev/binderfs/binder

# Video recording, part 1. The app writes microphone data to the host's
# /dev/socket/micshm, camera_service reads the container's FIFO of that name:
# make them one, or both block in open() and record() hangs.
micshm=/run/pocojban-probe/property-source/socket/micshm  # container /dev/socket
[ "$micshm" -ef /dev/socket/micshm ] || mount --bind $micshm /dev/socket/micshm || echo micshm-bind-failed
# The app stops writing after 1 s without a reader: give the FIFO room.
systemctl is-active -q pj-micshm || { systemctl reset-failed pj-micshm 2>/dev/null
    systemd-run -q --unit=pj-micshm --collect python3 "${0%/*}/micshm-buffer.py" /dev/socket/micshm; }

# Part 2. There is no AudioFlinger and camera_service would wait for it forever:
# overlay a patched copy of its library (see patch-audioclient.py). Until reboot.
lib=/system/lib/libaudioclient.so
if ! inandroid "grep -q ' $lib ' /proc/mounts"; then
    python3 "${0%/*}/patch-audioclient.py" /var/lib/lxc/android/rootfs$lib /run/pj-libaudioclient.so &&
        inandroid "cat > /dev/pj-libaudioclient.so && chmod 644 /dev/pj-libaudioclient.so &&
            mount -o bind /dev/pj-libaudioclient.so $lib" < /run/pj-libaudioclient.so ||
        echo audioclient-patch-failed
fi

# For about the first 100 s of a boot only root can read Android's properties.
# The software codec service then gets no platform version and never registers.
asmedia() { lxc-attach -n android --clear-env -u 1046 -g 1000 -- "$@"; }
n=0
until [ -n "$(asmedia /system/bin/getprop ro.build.version.sdk 2>/dev/null)" ]; do
    n=$((n + 1)); [ "$n" -lt 60 ] || { echo properties-not-readable; exit 1; }
    sleep 5
done

# uid mediacodec, gid system. The processes rename themselves, so stop by name.
omx=/vendor/bin/hw/android.hardware.media.omx@1.0-service
c2=/vendor/bin/hw/android.hardware.media.c2@1.2-mediatek-64b
# vpud loads the video processor firmware; without it the hardware encoder cannot
# open (EPERM from /dev/video*).
for u in omx:media.codec:$omx \
         c2:${c2##*/}:$c2 \
         swcodec:media.swcodec:/apex/com.android.media.swcodec/bin/mediaswcodec \
         vpud:vpud:/vendor/bin/vpud; do
    unit=pj-${u%%:*} bin=${u##*:} name=${u#*:}; name=${name%:*}
    systemctl stop $unit 2>/dev/null; inandroid "kill \$(pidof $name) 2>/dev/null"
    systemctl reset-failed $unit 2>/dev/null
    # the vendor codec sometimes segfaults after start, and media-hub then hangs
    systemd-run --unit=$unit --collect -p Restart=on-failure -p RestartSec=2 lxc-attach -n android --clear-env -u 1046 -g 1000 -- $bin || exit 1
done
# Both the vendor ("default") and the software store are required: media-hub waits
# for the vendor one forever. Its service has segfaulted at start once, so restart.
n=0
until stores=$(inandroid 'lshal -i 2>/dev/null | grep IComponentStore') &&
        echo "$stores" | grep -q IComponentStore/software && echo "$stores" | grep -q IComponentStore/default; do
    n=$((n + 1)); [ "$n" -lt 10 ] || { echo codecs-not-registered; exit 1; }
    sleep 3
    systemctl is-active -q pj-c2 || { echo c2-restart; systemctl reset-failed pj-c2 2>/dev/null
        systemd-run --unit=pj-c2 --collect -p Restart=on-failure -p RestartSec=2 lxc-attach -n android --clear-env -u 1046 -g 1000 -- $c2; }
done
echo codecs-ready
