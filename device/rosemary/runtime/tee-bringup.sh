#!/bin/sh
# TEE (Microtrust beanpod) in the Android container (root). The camera's first
# image job waits for it. The stock microtrust.rc is masked, so start its daemon
# by hand with the same arguments. No RPMB node: the TEE cannot write that area.
# A boot image with the TEE stage starts it from Android init, but the container's
# ueventd makes no TEE nodes: make them here. The waiting daemon picks them up;
# never restart it, stopping a booted teei_daemon leaves it stuck (2026-11-29).
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android

for n in /dev/isee_tee0 /dev/teei_client /dev/teei_config /dev/teei_fp /dev/tz_vfs /dev/ut_keymaster; do
    [ -c $n ] || { echo "no-$n"; exit 1; }
    set -- $(stat -c '%t %T' $n)
    maj=$((0x$1)) min=$((0x$2))
    echo "c $maj:$min rwm" > $cg/devices.allow && echo "c $maj:$min rwm" > $cg/init/devices.allow || exit 1
    inandroid "[ -e $n ] || mknod $n c $maj $min; chown 1000:1000 $n; chmod 660 $n" || exit 1
done
# /data in the container is in RAM, so the TEE's storage starts empty each boot
inandroid 'for d in "" /system /ta /tee /tee/tas /tee_log /tee_00 /tee_01 /tee_02 /tee_03 /tee_04 /tee_05 \
    /tee_06 /tee_07 /tee_08 /tee_09 /tee_0A /tee_0B /tee_0C /tee_0D /tee_0E /tee_0F; do
    mkdir -p /data/vendor/thh$d; chown 1000:1000 /data/vendor/thh$d; chmod 700 /data/vendor/thh$d; done' || exit 1

if [ "$(inandroid 'getprop init.svc.teei_daemon')" = running ]; then
    sleep 3
    [ "$(inandroid 'getprop init.svc.teei_daemon')" = running ] || { echo teei-died; exit 1; }
    echo tee-ready from-init
    exit 0
fi

args=
for u in 020b0000000000000000000000000000 020f0000000000000000000000000000 06090000000000000000000000000000 \
    05120000000000000000000000000000 40188311faf343488db888ad39496f9a 07060000000000000000000000007169 \
    4be4f7dc1f2c11e5b5f7727283247c7f 9073f03a9618383bb1856eb3f990babd 08050000000000000000000000003419 \
    5020170115e016302017012521300000 0f5eed3c3b5a47afacca69a84bf0efad 07407000000000000000000000000000 \
    05160000000000000000000000000000 91dba524a6e24909acc48abd7163121a 08070000000000000000000000008270 \
    09080000000000000000000000009381; do args="$args -r $u"; done
for u in 08030000000000000000000000000000 85f630e0f0964c5fa2cc268ce04e3da3 98fb95bcb4bf42d26473eae48690d7ea \
    7b66512021214487ba710a51d7ea78fe 09010000000000000000000000000000; do args="$args -t $u"; done
systemctl is-active -q pj-teei || {
    systemctl reset-failed pj-teei 2>/dev/null
    systemd-run -q --unit=pj-teei --collect lxc-attach -n android --clear-env -u 1000 -g 1000 -- \
        /vendor/bin/teei_daemon $args || exit 1
}
sleep 3
systemctl is-active -q pj-teei || { echo teei-died; exit 1; }
echo "tee-ready soter=$(inandroid 'getprop vendor.soter.teei.init')"
