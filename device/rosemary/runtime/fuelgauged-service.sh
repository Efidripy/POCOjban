#!/bin/sh
# Keep the stock MediaTek fuelgauged running in the android container (rosemary).
# State lives in a container tmpfs and is mirrored to the host disk; no NV partition is used.
set -u
export LC_ALL=C
home=/userdata/system-data/pocojban-fuelgauge
saved=$home/state

in_android() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }

save() {
    [ -n "${live:-}" ] && [ -f "$live/fg/old_fg_data" ] || return 0
    mkdir -p "$saved/fg" && cp "$live/fg/old_fg_data" "$saved/fg/old_fg_data.new" &&
        mv "$saved/fg/old_fg_data.new" "$saved/fg/old_fg_data" && sync "$saved/fg/old_fg_data"
}

stop_daemon() { pkill -TERM -x fuelgauged 2>/dev/null; sleep 2; pkill -KILL -x fuelgauged 2>/dev/null; :; }

[ "${1:-}" != stop ] || { stop_daemon; exit 0; }

n=0
until [ "$(lxc-info -n android -sH 2>/dev/null)" = RUNNING ] &&
      in_android '[ -x /vendor/bin/fuelgauged ] && [ -f /linkerconfig/ld.config.txt ]' 2>/dev/null; do
    n=$((n + 1)); [ "$n" -lt 120 ] || { echo android-not-ready; exit 1; }
    sleep 5
done

stop_daemon
in_android 'grep -q " /mnt/vendor/nvcfg tmpfs " /proc/mounts ||
    { mkdir -p /mnt/vendor/nvcfg &&
      mount -t tmpfs -o mode=0770,uid=1000,gid=1000,size=4m,nosuid,nodev,noexec tmpfs /mnt/vendor/nvcfg; }' ||
    { echo state-dir-failed; exit 1; }
live=/proc/$(lxc-info -n android -pH)/root/mnt/vendor/nvcfg
if [ -f "$saved/fg/old_fg_data" ] && [ ! -f "$live/fg/old_fg_data" ]; then
    mkdir -p "$live/fg" && cp "$saved/fg/old_fg_data" "$live/fg/old_fg_data" &&
        chown -R 1000:1000 "$live/fg" && echo state-restored
fi

lxc-attach -n android --clear-env -u 1000 -g 1000 -- /vendor/bin/fuelgauged &
job=$!
trap 'save; stop_daemon; exit 0' TERM INT HUP
echo fuelgauged-started
ticks=0
while kill -0 "$job" 2>/dev/null; do
    sleep 10 & wait $!
    ticks=$((ticks + 1))
    [ $((ticks % 30)) -ne 1 ] || save
done
wait "$job"; rc=$?
save
echo "fuelgauged-exited rc=$rc"
exit 1
