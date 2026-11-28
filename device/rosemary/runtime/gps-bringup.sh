#!/bin/sh
# Runtime GPS bring-up for rosemary (root): mnld, the vendor GNSS HAL, then the
# location service. mtk_agpsd (online SUPL assistance) is not started.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android
mnld=/vendor/bin/mnld
hal=/vendor/bin/hw/android.hardware.gnss-service.mediatek

set -- $(ls -l /dev/stpgps | awk '{sub(",","",$5); print $5, $6}')
echo "c $1:$2 rwm" > $cg/devices.allow && echo "c $1:$2 rwm" > $cg/init/devices.allow || exit 1
inandroid "[ -e /dev/stpgps ] || mknod /dev/stpgps c $1 $2; chown 1021:1021 /dev/stpgps; chmod 660 /dev/stpgps
    mkdir -p /data/vendor/gps && chown 1021:1000 /data/vendor/gps && chmod 771 /data/vendor/gps" || exit 1

systemctl stop lomiri-location-service.service pj-gnss pj-mnld 2>/dev/null
pkill -f "^$hal" 2>/dev/null; pkill -f "^$mnld" 2>/dev/null; sleep 1
for u in mnld:$mnld gnss:$hal; do
    systemctl reset-failed pj-${u%%:*} 2>/dev/null
    systemd-run --unit=pj-${u%%:*} --collect lxc-attach -n android --clear-env -u 1021 -g 1000 -- ${u#*:} || exit 1
    sleep 3
done
n=0
until inandroid 'lshal 2>/dev/null | grep -q "gnss@2.1::IGnss/default"'; do
    n=$((n + 1)); [ "$n" -lt 6 ] || { echo gnss-not-registered; exit 1; }
    sleep 3
done
systemctl reset-failed lomiri-location-service.service 2>/dev/null
: > /run/pocojban-gps-hal
timeout 90 systemctl start lomiri-location-service.service || exit 1
echo gps-ready
