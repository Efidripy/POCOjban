#!/bin/sh
# Runtime Bluetooth bring-up for rosemary (root). Modules: halium/bluetooth.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
modules=/userdata/system-data/pocojban-bluetooth/modules
hal=/vendor/bin/hw/android.hardware.bluetooth@1.1-service-mediatek
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android

for m in ecdh_generic rfkill bluetooth hci_vhci rfcomm bnep hidp; do
    grep -q "^$m " /proc/modules || insmod $modules/$m.ko || exit 1
done

# the connectivity driver creates the node some time after Android starts
n=0
until [ -c /dev/stpbt ]; do n=$((n + 1)); [ "$n" -lt 60 ] || { echo no-stpbt; exit 1; }; sleep 2; done
ma=$(ls -l /dev/stpbt | awk '{sub(",","",$5); print $5}')
echo "c $ma:0 rwm" > $cg/devices.allow && echo "c $ma:0 rwm" > $cg/init/devices.allow || exit 1
# The values wmt_loader and nvram_daemon would set; neither runs here, and the
# NV partitions stay unmounted, so the HAL uses its default calibration.
inandroid "[ -e /dev/stpbt ] || mknod /dev/stpbt c $ma 0; chown 1002:1002 /dev/stpbt; chmod 660 /dev/stpbt
    setprop persist.vendor.connsys.chipid 0x6785
    setprop vendor.connsys.driver.ready yes
    setprop vendor.service.nvram_init Ready" || exit 1

# Stopping the unit leaves the HAL alive inside the container, holding the chip.
systemctl stop bluebinder.service pj-bthal 2>/dev/null; pkill -f "^$hal" 2>/dev/null; sleep 2
systemctl reset-failed pj-bthal bluebinder.service 2>/dev/null
systemd-run --unit=pj-bthal --collect lxc-attach -n android --clear-env -u 1002 -g 1000 -- $hal || exit 1
sleep 3
: > /run/pocojban-bt-hal
timeout 90 systemctl start bluebinder.service || exit 1
systemctl restart bluetooth.service
n=0
# not btmgmt: it prints nothing when stdin is not a pipe
until hciconfig hci0 2>/dev/null | grep -q 'UP RUNNING'; do
    n=$((n + 1)); [ "$n" -lt 6 ] || { echo bt-no-controller; exit 1; }
    sleep 5
done
echo bt-ready
