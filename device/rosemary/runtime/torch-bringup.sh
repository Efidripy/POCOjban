#!/bin/sh
# Flashlight quick toggle (root): run torch-bridge.py and point the power
# indicator at its FIFO through a private deviceinfo directory. The settings
# persist in the phone user's home, so later boots only need the service.
set -u
export LC_ALL=C
fifo=/run/pocojban-torch/ctl
systemctl stop pj-torch 2>/dev/null; systemctl reset-failed pj-torch 2>/dev/null
systemd-run -q --unit=pj-torch --collect python3 "${0%/*}/torch-bridge.py" $fifo phablet || exit 1
n=0
until [ -p $fifo ]; do n=$((n + 1)); [ "$n" -lt 10 ] || { echo torch-fifo-missing; exit 1; }; sleep 1; done

su phablet -s /bin/sh -c 'export XDG_RUNTIME_DIR=/run/user/32011
    info=$HOME/.config/pocojban-deviceinfo
    drop=$HOME/.config/systemd/user/ayatana-indicator-power.service.d/pocojban-torch.conf
    new="[Service]
Environment=DEVICEINFO_DEVICE_PATH=$info"
    mkdir -p "$info" "${drop%/*}"
    printf "rosemary:\n  FlashlightBackend: sysfs\n  FlashlightSysfsPath: %s\n  FlashlightSimpleEnableValue: \"1\"\n  FlashlightSimpleDisableValue: \"0\"\n" "$1" > "$info/rosemary.yaml"
    [ "$new" = "$(cat "$drop" 2>/dev/null)" ] || { echo "$new" > "$drop"; systemctl --user daemon-reload; }
    pid=$(systemctl --user show -p MainPID --value ayatana-indicator-power)
    tr "\0" "\n" < /proc/$pid/environ | grep -qx "DEVICEINFO_DEVICE_PATH=$info" ||
        timeout 30 systemctl --user restart ayatana-indicator-power' sh $fifo </dev/null || exit 1
echo torch-ready
