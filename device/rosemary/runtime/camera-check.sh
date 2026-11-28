#!/bin/sh
# Camera self-test without the owner (root): `camera-check.sh photo` takes three
# pictures, `camera-check.sh video [WIDTHxHEIGHT [CLIPS]]` records five-second clips
# one after another, as the app would, and prints the length of every track.
# Prints only events and
# file sizes; the captured files are deleted, never copied off the phone.
set -u
# PJ_CAMERA=N picks another camera, PJ_HIDDEN=1 shows nothing on the screen
export LC_ALL=C
mode=${1:-photo}
size=${2:-1280x720}
clips=${3:-1}
case $clips in [1-9]) ;; *) echo "bad clip count"; exit 2 ;; esac
camera=${PJ_CAMERA:-0}  # index into QtMultimedia.availableCameras
case $camera in *[!0-9]*) echo "bad camera index"; exit 2 ;; esac
[ "${PJ_HIDDEN:-}" = 1 ] && visible=false || visible=true
case $size in *[!0-9x]*) echo "bad size"; exit 2 ;; esac
case $mode in photo|video) ;; *) echo "usage: $0 photo|video"; exit 2 ;; esac
t=$(mktemp -d) && chmod 755 "$t" || exit 1
out=/home/phablet/.cache/pj-camera-check
trap 'rm -rf "$t"; rm -f "$out"/*; rmdir "$out" 2>/dev/null' EXIT
su phablet -s /bin/sh -c "mkdir -p $out" </dev/null || exit 1
cat > "$t/cam.qml" <<Q
import QtQuick 2.4
import QtQuick.Window 2.2
import QtMultimedia 5.4
Window {
    visible: $visible; width: 360; height: 640
    property int step: 0
    Camera {
        id: cam
        deviceId: QtMultimedia.availableCameras[$camera].deviceId
        captureMode: "$mode" == "video" ? Camera.CaptureVideo : Camera.CaptureStillImage
        flash.mode: Camera.FlashOff
        imageCapture {
            onImageSaved: console.log("pj photo-saved")
            onCaptureFailed: console.log("pj photo-failed " + message)
        }
        videoRecorder {
            resolution: "$size"
            onRecorderStateChanged: console.log("pj recorder-state " + cam.videoRecorder.recorderState)
            onErrorStringChanged: console.log("pj recorder-error " + cam.videoRecorder.errorString)
        }
        onError: console.log("pj camera-error " + errorString)
    }
    VideoOutput { anchors.fill: parent; source: cam }
    Component.onCompleted: console.log("pj cameras " + QtMultimedia.availableCameras.map(function(c) { return c.deviceId + ":" + c.position }).join(" "))
    Timer {
        interval: 5000; running: true; repeat: true
        onTriggered: {
            step++
            console.log("pj step " + step + " status=" + cam.cameraStatus)
            if ("$mode" == "photo") {
                if (step <= 3) cam.imageCapture.captureToLocation("$out/p" + step + ".jpg")
                else Qt.quit()
            } else if (step <= 2 * $clips) {
                if (step % 2) {
                    cam.videoRecorder.outputLocation = "$out/v" + step + ".mp4"
                    cam.videoRecorder.record()
                } else cam.videoRecorder.stop()
            } else Qt.quit()
        }
    }
}
Q
chmod 644 "$t/cam.qml"
su phablet -s /bin/sh -c "XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus \
    MIR_SOCKET=/run/user/32011/mir_socket QT_QPA_PLATFORM=ubuntumirclient \
    LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libtls-padding.so timeout 100 qmlscene $t/cam.qml" </dev/null >"$t/qml.log" 2>&1
rc=$?; echo "exit=$rc"
[ "$rc" = 0 ] || grep -vE "^qml: pj |Binding" "$t/qml.log" | tail -12 | cut -c1-200
grep -E "pj |bad_function|what\(\)|Could not connect|platform plugin" "$t/qml.log" | sed 's/^qml: //' | cut -c1-160
ls -l "$out" | awk 'NR>1 {print "file " $9 " bytes=" $5}'
for f in "$out"/*.mp4; do [ -f "$f" ] && python3 "${0%/*}/mp4-tracks.py" "$f"; done
echo "camhal=$(systemctl is-active pj-camhal) camsvc=$(systemctl is-active pj-camsvc)"
