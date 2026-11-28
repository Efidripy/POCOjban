#!/bin/sh
# Modem on COPIES of the NV partitions (root). Owner allowed it on 2026-11-28.
# The modem writes to nvdata and protect1/2, which hold the IMEI: it gets copies
# in RAM; the partitions stay read-only and are never mounted. All it writes is
# lost at reboot. Run by hardware-boot.sh. Usage: modem-bringup.sh [files|md|ril]
set -u
export LC_ALL=C
step=${1:-ril}
case $step in files|md|ril) ;; *) echo "usage: $0 [files|md|ril]"; exit 2 ;; esac
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android
parts=/dev/disk/by-partlabel

# Fail closed: nothing here may run if a real partition could be written.
for n in nvram nvdata nvcfg persist protect1 protect2 proinfo; do
    [ "$(blockdev --getro $parts/$n)" = 1 ] || { echo "$n-is-writable, refusing"; exit 1; }
done
! grep -qE '^b ' $cg/devices.list $cg/init/devices.list || { echo container-has-block-devices; exit 1; }

# 1. copies. Once per boot: do not pull the files from under a running modem.
if ! inandroid 'grep -q " /mnt/vendor/nvdata tmpfs " /proc/mounts'; then
    work=$(mktemp -d /run/pj-md.XXXXXX) || exit 1
    trap 'umount "$work/mnt" 2>/dev/null; rm -rf "$work"' EXIT
    chmod 700 "$work" && mkdir "$work/mnt" || exit 1
    for pair in nvdata:nvdata:64m protect1:protect_f:8m protect2:protect_s:8m; do
        name=${pair%%:*} rest=${pair#*:}
        dir=/mnt/vendor/${rest%:*} size=${rest#*:}
        # read the partition once, then work on the image only
        dd if=$parts/$name of="$work/img" bs=1M status=none || exit 1
        mount -o loop,ro,noload -t ext4 "$work/img" "$work/mnt" || exit 1
        meta=$(stat -c '%u:%g %a' "$work/mnt")
        inandroid "mkdir -p $dir && mount -t tmpfs -o size=$size,nosuid,nodev,noexec tmpfs $dir &&
            chown ${meta% *} $dir && chmod ${meta#* } $dir" || exit 1
        tar -C "$work/mnt" --numeric-owner -cf - . | inandroid "tar -C $dir -xpf -" || exit 1
        # Stock daemons get both groups system and radio; lxc-attach gives one. On
        # these copies hand everything to group system, which all of them get.
        inandroid "chgrp -R 1000 $dir && chmod -R g+rwX $dir" || exit 1
        echo "$name copied: $(find "$work/mnt" -type f | wc -l) files, in container $(inandroid "find $dir -type f | wc -l")"
        umount "$work/mnt" && rm "$work/img" || exit 1
    done
    inandroid 'mkdir -p /data/vendor/mdlpm /data/vendor_de/md && chown 1000:1000 /data/vendor/mdlpm /data/vendor_de/md'
    # The modem libraries also look up otp, md1img_a (radio data) and para by
    # name, and take the link target's kernel name to look in /sys/block. So:
    # plain files in RAM called like the real devices (not device nodes).
    inandroid 'mkdir -p /dev/block &&
        mount -t tmpfs -o size=210m,nosuid,nodev,noexec tmpfs /dev/block && chmod 755 /dev/block &&
        mkdir /dev/block/by-name' || exit 1
    for name in otp md1img_a para; do
        copy=/dev/block/$(basename "$(readlink -f $parts/$name)")
        dd if=$parts/$name bs=1M status=none | inandroid "cat > $copy && chown 1000:1000 $copy && chmod 660 $copy &&
            ln -s $copy /dev/block/by-name/$name" || exit 1
        [ "$(inandroid "stat -c %s $copy")" = "$(blockdev --getsize64 $parts/$name)" ] || { echo "$name-copy-short"; exit 1; }
        echo "$name copied"
    done
fi
[ "$step" != files ] || exit 0

# 2. devices: stock ueventd.rc has radio:radio; group system for the same reason
for n in /dev/ccci* /dev/ttyC*; do
    [ -c "$n" ] || continue
    case $n in *_aud|*_pcm_*|*raw_audio) owner=1005:1005 ;; *) owner=1001:1000 ;; esac
    set -- $(stat -c '%t %T' "$n")
    maj=$((0x$1)) min=$((0x$2))
    echo "c $maj:$min rwm" > $cg/devices.allow && echo "c $maj:$min rwm" > $cg/init/devices.allow || exit 1
    inandroid "[ -e $n ] || mknod $n c $maj $min; chown $owner $n; chmod 660 $n" || exit 1
done

start() { # UNIT UID GID BINARY [ARGS]
    unit=pj-$1 u=$2 g=$3; shift 3
    systemctl is-active -q $unit && return 0
    systemctl reset-failed $unit 2>/dev/null
    systemd-run -q --unit=$unit --collect -p RemainAfterExit=yes \
        lxc-attach -n android --clear-env -u $u -g $g -- "$@" || exit 1
}

# 3. the modem itself
# The modem asks for this MIUI property; MIUI's system partition used to set it.
# vendor says ro.product.mod_device=rosemary_p_global.
inandroid '[ -n "$(getprop ro.miui.build.region)" ] || setprop ro.miui.build.region global'
start nvramd 0 1000 /vendor/bin/nvram_daemon
start nvramhal 0 1000 /vendor/bin/hw/vendor.mediatek.hardware.nvram@1.1-service
sleep 3
start mdinit 1000 1000 /vendor/bin/ccci_mdinit 0
start mdrpcd 1001 1000 /vendor/bin/ccci_rpcd 0
n=0
until grep -q 'md1:4' /sys/kernel/ccci/boot; do
    n=$((n + 1)); [ "$n" -lt 20 ] || { echo "modem-not-ready $(cat /sys/kernel/ccci/boot)"; exit 1; }
    sleep 2
done
# it reports ready and can still stop on an assert a moment later
sleep 10
grep -q 'md1:4' /sys/kernel/ccci/boot || { echo "modem-crashed $(cat /sys/kernel/ccci/boot)"; exit 1; }
echo modem-ready
[ "$step" != md ] || exit 0

# 4. radio interface layer for ofono
# stock init.rc makes this directory; the multiplexer puts its ports there
inandroid 'mkdir -p /dev/radio && chown 1001:1001 /dev/radio && chmod 770 /dev/radio' || exit 1
start gsmmux 1001 1000 /vendor/bin/gsm0710muxd -s /dev/ttyC0 -f 512 -n 8 -m basic
sleep 3
start rild 1001 1000 /vendor/bin/hw/mtkfusionrild -l libmtk-ril.so
n=0
until inandroid 'lshal -i 2>/dev/null | grep -q "android.hardware.radio@.*IRadio/slot1"'; do
    n=$((n + 1)); [ "$n" -lt 10 ] || { echo radio-not-registered; exit 1; }
    sleep 3
done
echo ril-ready

# 5. ofono: Ubuntu Touch picks the old ril plugin by default; this modem needs
# ofono-binder-plugin and its two phone slots. Everything lives in /run.
# nsenter: an adb shell has its own mount namespace, ofono would not see a mount.
nsenter -t 1 -m sh -c 'grep -q " /etc/ofono " /proc/mounts ||
    { mkdir -p /run/pj-ofono && cp -a /etc/ofono/. /run/pj-ofono/ && mount --bind /run/pj-ofono /etc/ofono; }' || exit 1
# radioInterface 1.4: this rild forwards its 108-byte signal strength only to
# 1.4 and newer clients; below that it drops it and the panel shows no signal.
cat > /run/pj-ofono/binder.conf <<'EOF'
[Settings]
ExpectSlots = slot1,slot2
IgnoreSlots = imsAospSlot1,imsAospSlot2,imsSlot1,imsSlot2,mtkSlot1,mtkSlot2,se1,se2,em1,em2

[slot1]
path = /ril_0
slot = 0
extPlugin = mtk
radioInterface = 1.4

[slot2]
path = /ril_1
slot = 1
extPlugin = mtk
radioInterface = 1.4
EOF
mkdir -p /run/systemd/system/ofono.service.d
cat > /run/systemd/system/ofono.service.d/zz-pocojban.conf <<'EOF'
[Service]
ExecStart=
ExecStart=/usr/sbin/ofonod -P stktest,sap,udev,dun,smart,hfp,hfp_bluez5,provision,ril --nodetach
Environment=OFONO_SYSTEM_APNDB_PATH=/usr/share/lineageos-apndb/apns-conf.xml
EOF
systemctl daemon-reload && systemctl restart ofono || exit 1
n=0
until busctl --system call org.ofono / org.ofono.Manager GetModems 2>/dev/null | grep -q '/ril_0'; do
    n=$((n + 1)); [ "$n" -lt 20 ] || { echo ofono-has-no-modem; exit 1; }
    sleep 3
done
echo ofono-ready
