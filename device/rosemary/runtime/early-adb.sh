#!/bin/sh
# Bring up the boot image's own USB ADB right after Android instead of after the
# probe's ~210 s of sleeps (root). The probe's later call then stops at its guard.
set -u
export LC_ALL=C
state=${STATE:-/userdata/system-data/pocojban-early-adb}
helper=${HELPER:-/run/pocojban-probe/start-usb-adb}
g=${GADGET:-/sys/kernel/config/usb_gadget/g1}

# Armed once per boot: a boot that dies in here leaves it off.
[ -e "$state/armed" ] || { echo not-armed; exit 0; }
[ -f "$helper" ] || { echo no-helper; exit 0; }
[ ! -e "$g" ] || { echo gadget-exists; exit 0; }

n=0 # adbd keeps its keys under /android/data, so wait for the container
until [ "$(lxc-info -n android -sH 2>/dev/null)" = RUNNING ] &&
    lxc-attach -n android --clear-env -- /system/bin/sh -c 'pidof hwservicemanager' >/dev/null 2>&1; do
    n=$((n + 1)); [ "$n" -lt "${TRIES:-60}" ] || { echo android-not-ready; exit 1; }
    sleep 2
done

rm "$state/armed" && sync || exit 1
out=$(sh "$helper"); echo "$out"
if [ "$out" = usb-adb-step=ready ]; then
    # trial: stay off until someone who reached the phone over this ADB re-arms
    if [ -e "$state/trial" ]; then rm "$state/trial"; else touch "$state/armed"; fi
    exit 0
fi
# A half-built gadget would make the probe's own later attempt fail: remove it.
if [ -d "$g" ] && [ -z "$(cat "$g/UDC" 2>/dev/null)" ]; then
    systemctl stop adbd.service
    umount /dev/usb-ffs/adb 2>/dev/null
    rm -f "$g/os_desc/c.1" "$g/configs/c.1/ffs.adb"
    rmdir "$g/configs/c.1/strings/0x409" 2>/dev/null
    rmdir "$g/configs/c.1" "$g/functions/ffs.adb" "$g/strings/0x409" "$g" || echo gadget-left-behind
fi
exit 1
