#!/bin/sh
# Confined apps (root): the graphics buffers here carry a /dev/ashmem descriptor,
# and without this rule the app never gets its first frame (UI-STARTUP-LIVE-448).
# Owner allowed it on 2026-11-28; the same line is in the audio and camera groups.
# Undone by a reboot; pocojban-hardware.service reapplies it.
set -u
export LC_ALL=C
d=/usr/share/apparmor/hardware/graphics.d
copy=/run/pocojban-graphics.d
host() { nsenter -t 1 -m -- "$@"; }  # the rule must be visible to every later compile
host umount $d 2>/dev/null
host sh -c "rm -rf $copy && cp -r $d $copy && echo '  /dev/ashmem rw,' > $copy/pocojban &&
    chmod 755 $copy && chmod 644 $copy/* && mount --bind $copy $d" || exit 1
n=0 failed=0
for p in /var/lib/apparmor/profiles/click_*; do
    [ -f "$p" ] || continue
    # --skip-cache: keep the rule out of the compiled cache on disk
    host apparmor_parser -r --skip-cache "$p" && n=$((n + 1)) || failed=$((failed + 1))
done

# Messaging segfaults at start while preloading its new-message sheet (null
# dereference in Qt's asynchronous QML creation); load the sheet when opened.
qml=/usr/share/lomiri-messaging-app/MessagingBottomEdge.qml
host umount $qml 2>/dev/null
if grep -q 'preloadContent: true' $qml; then
    host sh -c "sed 's/preloadContent: true/preloadContent: false/' $qml > /run/pocojban-bottomedge.qml &&
        chmod 644 /run/pocojban-bottomedge.qml && mount --bind /run/pocojban-bottomedge.qml $qml" &&
        echo messaging-ready || echo messaging-patch-failed
fi

echo "apps-ready profiles=$n failed=$failed"
[ "$failed" = 0 ]
