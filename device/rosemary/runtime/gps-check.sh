#!/bin/sh
# Ask for a position for SECONDS and report how many arrive (root).
# Only the count and accuracy are printed, never coordinates. The NMEA lines in
# the container log show no fix even while clients get positions: do not use them.
set -u
export LC_ALL=C
secs=${1:-60}
t=$(mktemp -d) && chmod 755 "$t" || exit 1
trap 'rm -rf "$t"' EXIT
cat > "$t/pos.qml" <<'Q'
import QtQuick 2.0
import QtPositioning 5.2
Item {
    PositionSource {
        name: "lomiri"; active: true; preferredPositioningMethods: PositionSource.SatellitePositioningMethods
        onPositionChanged: console.log("fix acc_m=" + Math.round(position.horizontalAccuracy))
    }
}
Q
chmod 644 "$t/pos.qml"
su phablet -s /bin/sh -c "XDG_RUNTIME_DIR=/run/user/32011 QT_QPA_PLATFORM=offscreen timeout $secs qmlscene $t/pos.qml" </dev/null >"$t/qml.log" 2>&1
echo "client_fixes=$(grep -c 'fix acc_m' "$t/qml.log") best_acc_m=$(sed -n 's/.*fix acc_m=//p' "$t/qml.log" | sort -n | head -1)"
