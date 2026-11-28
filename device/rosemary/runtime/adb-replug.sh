#!/bin/sh
# adbd keeps a dead transport after the cable is pulled (the host shows
# "offline"): restart it once a host has enumerated the gadget again (root).
set -u
g=${GADGET_UDC:-/sys/kernel/config/usb_gadget/g1/UDC}
vbus=${VBUS:-/sys/class/power_supply/usb/online}
state=${STATE_FILE:-/sys/class/udc/usb0/state}
unplugged=
while sleep "${INTERVAL:-2}"; do
    # vbus, not the gadget state: our own unbind below must not count as a pull
    [ "$(cat "$vbus")" = 1 ] || { unplugged=1; continue; }
    [ -n "$unplugged" ] && [ "$(cat "$state")" = configured ] || continue
    unplugged=
    udc=$(cat "$g"); [ -n "$udc" ] || continue
    echo > "$g"
    timeout 20 systemctl restart adbd.service
    sleep "${INTERVAL:-2}"
    echo "$udc" > "$g"
    echo adbd-restarted-after-replug
done
