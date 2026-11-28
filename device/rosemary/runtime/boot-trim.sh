#!/bin/sh
# Mask units that can never start on rosemary yet and only keep the boot waiting (root).
# Usage: boot-trim.sh apply|undo. Unmask each one when its hardware is brought up.
set -eu
units="biometryd.service serial-getty@ttyS0.service"
bt=/etc/systemd/system/bluebinder.service.d
gps=/etc/systemd/system/lomiri-location-service.service.d

case "${1:-}" in
    apply)
        systemctl mask $units; systemctl stop $units
        # These two wait for a flag that bt-/gps-bringup.sh set once their HAL runs.
        # Not `disable`: /etc/systemd/system is re-synced from the image on every
        # boot. The empty ExecStartPre drops a wait for an Android init property
        # that never appears here.
        systemctl unmask bluebinder.service lomiri-location-service.service
        mkdir -p $bt $gps
        printf '[Unit]
ConditionPathExists=/run/pocojban-bt-hal
[Service]
ExecStartPre=
' > $bt/pocojban.conf
        printf '[Unit]
ConditionPathExists=/run/pocojban-gps-hal
' > $gps/pocojban.conf
        systemctl daemon-reload ;;
    undo)
        systemctl unmask $units; rm -f $bt/pocojban.conf $gps/pocojban.conf
        systemctl daemon-reload ;;
    *) echo "usage: $0 apply|undo" >&2; exit 2 ;;
esac
