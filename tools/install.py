#!/usr/bin/env python3
"""Install the POCOjban add-on layer on a phone that already runs the base port.

    python tools/install.py check      # reads only
    python tools/install.py install
    python tools/install.py uninstall

It copies scripts and systemd units over ADB. It never flashes, formats or writes
a partition and never reboots. It does NOT install Ubuntu Touch: the phone must
already run the same base (see docs/GETTING-STARTED.md).
"""
import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ("device/rosemary/runtime", "halium/first-ui/runtime")  # public, lab
BASE = "/userdata/system-data"
STAGE = "/tmp/pj-runtime"
UNITS = ("pocojban-hardware", "pocojban-adb-replug", "pocojban-fuelgauge", "pocojban-early-adb")
HARDWARE = """aa-label-service.py apps-bringup.sh audio-bringup.sh autosleep.py boot-trim.sh
    bt-bringup.sh camera-bringup.sh camera-check.sh drain-log.py gps-bringup.sh gps-check.sh
    hardware-boot.sh kmsg-keep.py media-bringup.sh media-hub-aa-label.conf micshm-buffer.py
    modem-bringup.sh mp4-tracks.py patch-audio-device.py patch-audioclient.py patch-powerhal.py
    patch-tinyalsa.py pocojban-aa-label.service sensor-check.sh sensors-bringup.sh tee-bringup.sh
    torch-bridge.py torch-bringup.sh vibrator-bringup.sh""".split()
OTHER = {"pocojban-early-adb": ["early-adb.sh", "adb-replug.sh"],
         "pocojban-fuelgauge": ["fuelgauged-service.sh"]}
FILES = HARDWARE + sum(OTHER.values(), []) + [unit + ".service" for unit in UNITS]
# the only firmware this was ever run on
EXPECTED = {"device": "rosemary", "vendor": "V14.0.17.0.TFFMIXM", "ubuntu": "24.04",
            "kernel": "4.19.325-cip136-st20", "android": "RUNNING"}
FACTS = r'''a() { lxc-attach -n android --clear-env -- /system/bin/getprop "$1"; }
echo "device=$(a ro.product.vendor.device)"
echo "vendor=$(a ro.vendor.build.version.incremental)"
echo "ubuntu=$(. /etc/os-release; echo $VERSION_ID)"
echo "kernel=$(uname -r)"
echo "android=$(lxc-info -n android -sH)"
echo "battery=$(cat /sys/class/power_supply/battery/capacity)"
n=0; for p in nvram nvdata nvcfg persist protect1 protect2 proinfo; do
    [ "$(blockdev --getro /dev/disk/by-partlabel/$p)" = 1 ] || n=$((n + 1)); done
echo "nv_writable=$n"
echo "modules=$(ls ''' + BASE + r'''/pocojban-bluetooth/modules/*.ko 2>/dev/null | wc -l)"
'''


def problems(facts):
    """What differs from the tested phone: (blocking, only worth knowing)."""
    bad = ["%s is %r, tested only with %r" % (key, facts.get(key, ""), want)
           for key, want in EXPECTED.items() if facts.get(key) != want]
    if not facts.get("battery", "").isdigit() or int(facts["battery"]) < 40:
        bad.append("battery below 40% or unreadable")
    notes = []
    if facts.get("nv_writable") != "0":
        notes.append("factory partitions are not all read-only: the modem script will refuse to start")
    if facts.get("modules") in (None, "0"):
        notes.append("no Bluetooth modules: build them with device/rosemary/bluetooth/build-modules.sh")
    return bad, notes


def install_script():
    lines = ["set -eu", "cd " + STAGE,
             "install -d %s/pocojban-hardware %s %s/pocojban-bluetooth/modules" % (
                 BASE, " ".join("%s/%s" % (BASE, d) for d in OTHER), BASE)]
    for name in HARDWARE:
        mode = "644" if name.endswith((".service", ".conf")) else "755"
        lines.append("install -m %s %s %s/pocojban-hardware/" % (mode, name, BASE))
    for directory, names in OTHER.items():
        lines.append("install -m 755 %s %s/%s/" % (" ".join(names), BASE, directory))
    lines += ["install -m 644 %s /etc/systemd/system/" % " ".join(u + ".service" for u in UNITS),
              "sh %s/pocojban-hardware/boot-trim.sh apply" % BASE,
              "systemctl daemon-reload",
              # enable, not --now: the next boot starts everything in order
              "systemctl enable " + " ".join(UNITS),
              "touch %s/pocojban-early-adb/armed" % BASE,
              "rm -rf " + STAGE,
              "echo installed"]
    return "\n".join(lines) + "\n"


def uninstall_script():
    return "\n".join([
        "set -u",
        "systemctl disable " + " ".join(UNITS),
        "sh %s/pocojban-hardware/boot-trim.sh undo" % BASE,
        "rm -f " + " ".join("/etc/systemd/system/%s.service" % u for u in UNITS),
        "rm -f %s/pocojban-early-adb/armed" % BASE,
        "systemctl daemon-reload",
        "echo removed",
    ]) + "\n"


class Adb:
    def __init__(self, program, serial):
        self.command = [program] + (["-s", serial] if serial else [])

    def run(self, *args, script=None):
        done = subprocess.run(self.command + list(args), input=script and script.encode(),
                              capture_output=True, timeout=300)
        out = done.stdout.decode("utf-8", "replace").replace("\r", "")
        if done.returncode:
            raise SystemExit("adb %s failed: %s%s" % (
                args[0], out[-800:], done.stderr.decode("utf-8", "replace")[-800:]))
        return out

    def root(self, script):
        return self.run("shell", "sudo -n sh -s", script=script)


def source_directory():
    for relative in SOURCES:
        directory = ROOT / relative
        if all((directory / name).is_file() for name in FILES):
            return directory
    raise SystemExit("runtime files are missing; run from a complete checkout")


def push(adb):
    source = source_directory()
    with tempfile.TemporaryDirectory() as temporary:
        staged = Path(temporary) / "pj-runtime"
        staged.mkdir()
        for name in FILES:  # a Windows checkout may have CRLF, the phone must not
            (staged / name).write_bytes((source / name).read_bytes().replace(b"\r\n", b"\n"))
        adb.run("shell", "rm -rf " + STAGE)
        adb.run("push", str(staged), STAGE)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("action", choices=("check", "install", "uninstall"))
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--serial", help="needed if more than one device is connected")
    parser.add_argument("--yes", action="store_true", help="do not ask before changing the phone")
    parser.add_argument("--force", action="store_true", help="install on an untested firmware")
    args = parser.parse_args(argv)
    adb = Adb(args.adb, args.serial)

    facts = dict(line.split("=", 1) for line in adb.root(FACTS).splitlines() if "=" in line)
    bad, notes = problems(facts)
    for key, value in facts.items():
        print("  %s=%s" % (key, value))
    for text in bad:
        print("PROBLEM:", text)
    for text in notes:
        print("note:", text)
    if args.action == "check":
        return 1 if bad else 0
    if args.action == "install" and bad and not args.force:
        print("Not installed. --force overrides, at your own risk.")
        return 1
    if not args.yes and input("%s on this phone? Type yes: " % args.action) != "yes":
        return 1
    if args.action == "install":
        push(adb)
        print(adb.root(install_script()), end="")
    else:
        print(adb.root(uninstall_script()), end="")
    print("Reboot the phone to finish: adb shell sudo reboot")
    return 0


if __name__ == "__main__":
    sys.exit(main())
