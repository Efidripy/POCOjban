#!/bin/sh
# Runtime audio bring-up for rosemary (root). See AUDIO-LIVE-448. Everything here is undone by a reboot; pocojban-hardware.service reapplies it.
set -u
export LC_ALL=C
inandroid() { lxc-attach -n android --clear-env -- /system/bin/sh -c "$1"; }
user() { su phablet -s /bin/sh -c "XDG_RUNTIME_DIR=/run/user/32011 $1"; }
hal=/vendor/bin/hw/android.hardware.audio.service.mediatek

cg=/sys/fs/cgroup/devices/system.slice/lxc-android-config.service/pocojban-android
echo 'c 116:* rwm' > $cg/devices.allow && echo 'c 116:* rwm' > $cg/init/devices.allow || exit 1
ls -l /dev/snd | awk '$1 ~ /^c/ {sub(",","",$5); print $NF, $5, $6}' |
    inandroid 'mkdir -p /dev/snd; while read n ma mi; do [ -e /dev/snd/$n ] || mknod /dev/snd/$n c $ma $mi; chown 1000:1000 /dev/snd/$n; chmod 660 /dev/snd/$n; done' || exit 1
# PulseAudio loads the vendor HAL in-process, so it needs the host nodes itself.
# Not the audio DSP nodes: that DSP never becomes ready here.
for n in /dev/snd/* /dev/ccci_aud /dev/ccci_raw_audio /dev/usip; do
    [ -c "$n" ] && chgrp audio "$n" && chmod 660 "$n"
done
# libmisound.so corrupts the heap in its compressor and aborts PulseAudio on the
# first playback (core-backtrace.py). The playback aurisys scenarios must keep at
# least one library, so swap it for the stock MediaTek one.
# The adb shell has a private mount namespace, so mount in the one of init.
xml=/android/vendor/etc/aurisys_config.xml
host() { nsenter -t 1 -m -- "$@"; }
host umount $xml 2>/dev/null
host sh -c "sed 's/<library name=\"misound\"\/>/<library name=\"mtk_bessound\"\/>/' $xml > /run/pocojban-aurisys.xml &&
    chmod 644 /run/pocojban-aurisys.xml && mount --bind /run/pocojban-aurisys.xml $xml" || exit 1
# Voice calls were silent: in this 64-bit PulseAudio the HAL's stop_threshold -1
# reached the kernel as 4294967295 and the call PCM would not start.
tiny=/android/apex/com.android.vndk.v31/lib64/libtinyalsa.so
# next to this script: /run is noexec, a library mapped from there kills PulseAudio
fixed=${0%/*}/libtinyalsa-patched.so
host umount $tiny 2>/dev/null
host python3 "${0%/*}/patch-tinyalsa.py" $tiny $fixed &&
    chmod 644 $fixed && host mount --bind $fixed $tiny ||
    echo tinyalsa-patch-failed
# Speakerphone was silent: send the modem straight to the DAC in that path too.
dev=/android/vendor/etc/audio_device.xml
host umount $dev 2>/dev/null
host python3 "${0%/*}/patch-audio-device.py" $dev /run/pocojban-audio-device.xml &&
    chmod 644 /run/pocojban-audio-device.xml && host mount --bind /run/pocojban-audio-device.xml $dev ||
    echo speakerphone-patch-failed
chmod 666 /dev/ashmem
chmod 644 /android/linkerconfig/ld.config.txt
chmod 444 /run/pocojban-probe/property-source/properties/*
chgrp android_input /dev/input/event* && chmod 660 /dev/input/event*

# The HAL opens DL1 (primary), DL2 (fast) and DL3 (deep buffer) but never connects
# them to the DAC.
# CH1/CH2 feed the top speaker (RCV); CH3/CH4 feed the third DAC behind LOL,
# which is the bottom speaker (measured with the phone's microphones).
for dl in DL1 DL2 DL3; do
    for ch in "1 1" "2 2" "3 1" "4 2"; do
        set -- $ch
        amixer -q -c0 cset name="ADDA_DL_CH$1 ${dl}_CH$2" on || exit 1
    done
done
# Microphone through the audio DSP (never ready here) died as soon as a sound
# played during a recording, and stopping the video then hung (2026-11-29).
for c in dsp_captureul1_default_en dsp_captureraw_default_en; do
    amixer -q -c0 cset name=$c off || echo dsp-capture-not-off
done
systemctl stop pj-audiohal 2>/dev/null; pkill -f "^$hal" 2>/dev/null; sleep 1
systemd-run --unit=pj-audiohal --collect lxc-attach -n android --clear-env -u 1041 -g 1000 -- $hal || exit 1
n=0 # wait for the HAL to register, not a fixed pause
until lxc-attach -n android --clear-env -- /system/bin/sh -c 'lshal 2>/dev/null | grep -q "android.hardware.audio@.*IDevicesFactory/default"'; do
    n=$((n + 1)); [ "$n" -lt 20 ] || break; sleep 1
done
sleep 2
# Music must go through the deep buffer: the other outputs break up 10-40 times in
# 3 s here. droid-discover switches the deep buffer off, so load the card directly.
pa=/etc/pulse/touch.pa
host umount $pa 2>/dev/null
host sh -c "sed 's/^load-module module-droid-discover .*/load-module module-droid-card-30 voice_virtual_stream=true\nload-module module-droid-hidl helper=false/' $pa > /run/pocojban-touch.pa &&
    chmod 644 /run/pocojban-touch.pa && mount --bind /run/pocojban-touch.pa $pa" || exit 1
# Do not restart pulseaudio.socket: that stops media-hub, which hangs for 90 s.
user 'systemctl --user reset-failed pulseaudio.socket pulseaudio.service; systemctl --user start pulseaudio.socket; systemctl --user restart pulseaudio.service'
n=0 # wait for the card, not a fixed pause
until user 'pactl list short sinks' 2>/dev/null | grep -q sink.deep_buffer; do
    n=$((n + 1)); [ "$n" -lt 20 ] || break; sleep 1
done
sleep 1
user 'pactl set-sink-port sink.primary_output output-speaker; pactl set-default-sink sink.primary_output'
user 'pactl set-default-sink sink.deep_buffer' || echo no-deep-buffer
user 'pactl list short sinks'
