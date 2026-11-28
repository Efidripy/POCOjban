#!/bin/sh
# Sensor self-test (root): `sensor-check.sh [SECONDS]` reads the Qt sensors the
# way an app does and prints, once a second, the latest value of each and how
# much the accelerometer shook (spread of its magnitude, m/s^2). Needs the
# screen on. Nothing is stored.
set -u
export LC_ALL=C
seconds=${1:-6}
case $seconds in ''|*[!0-9]*) echo "usage: $0 [SECONDS]"; exit 2 ;; esac
t=$(mktemp -d) && chmod 755 "$t" || exit 1
trap 'rm -rf "$t"' EXIT
cat > "$t/s.qml" <<Q
import QtQuick 2.4
import QtQuick.Window 2.2
import QtSensors 5.2
Window {
    visible: true; width: 200; height: 200
    property var mags: []
    property int left: $seconds
    function show(s, f) { return s.reading ? f(s.reading) : (s.connectedToBackend ? "no-reading" : "no-backend") }
    Accelerometer {
        id: acc; active: true; dataRate: 100
        onReadingChanged: mags.push(Math.sqrt(reading.x * reading.x + reading.y * reading.y + reading.z * reading.z))
    }
    Gyroscope { id: gyro; active: true }
    Magnetometer { id: mag; active: true }
    Compass { id: compass; active: true }
    ProximitySensor { id: prox; active: true }
    LightSensor { id: light; active: true }
    OrientationSensor { id: orient; active: true }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            var n = mags.length, mean = 0, spread = 0, i
            for (i = 0; i < n; i++) mean += mags[i] / n
            for (i = 0; i < n; i++) spread += (mags[i] - mean) * (mags[i] - mean) / n
            mags = []
            console.log("pj samples=" + n + " shake=" + Math.sqrt(spread).toFixed(3)
                + " gyro=" + show(gyro, function(r) { return [r.x, r.y, r.z].map(function(v) { return v.toFixed(1) }).join(",") })
                + " mag=" + show(mag, function(r) { return Math.round(Math.sqrt(r.x*r.x + r.y*r.y + r.z*r.z) * 1e6) + "uT" })
                + " compass=" + show(compass, function(r) { return Math.round(r.azimuth) })
                + " near=" + show(prox, function(r) { return r.near })
                + " lux=" + show(light, function(r) { return r.illuminance })
                + " orient=" + show(orient, function(r) { return r.orientation }))
            if (--left <= 0) Qt.quit()
        }
    }
}
Q
chmod 644 "$t/s.qml"
su phablet -s /bin/sh -c "XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus \
    MIR_SOCKET=/run/user/32011/mir_socket QT_QPA_PLATFORM=ubuntumirclient \
    LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libtls-padding.so timeout $((seconds + 20)) qmlscene $t/s.qml" </dev/null >"$t/qml.log" 2>&1
rc=$?; echo "exit=$rc"
grep -o "pj samples.*" "$t/qml.log" | sed 's/^pj //'
[ "$rc" = 0 ] || grep -v "pj " "$t/qml.log" | tail -6 | cut -c1-160
