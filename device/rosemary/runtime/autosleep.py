#!/usr/bin/env python3
"""Suspend rosemary when it is idle (root).

The kernel has no /sys/power/autosleep, so repowerd never suspends the phone.
This writes "mem" once the screen has been off for a while and nothing asks to
stay awake. Anything that cannot be checked counts as a reason to stay awake.
--on-usb also suspends while a charger or computer is plugged in (testing).
"""
import glob
import json
import subprocess
import sys
import time

IDLE = 30  # seconds without any reason to stay awake, also after each resume
STEP = 5


def read(path):
    with open(path) as handle:
        return handle.read().strip()


def run(*command):
    return subprocess.run(command, capture_output=True, text=True, timeout=15, check=True).stdout


def sys_requests(text):
    """Number of repowerd suspend block requests in `repowerd-cli listsysrequests`."""
    section, count = None, 0
    for line in text.splitlines():
        if line.startswith("Listing "):
            section = line
        elif line.startswith("sender:") and section and "suspend block" in section:
            count += 1
    if section is None:
        raise ValueError("unexpected repowerd-cli output")
    return count


def sleep_blockers(reply):
    """Who holds a logind lock that forbids sleep (busctl --json ListInhibitors)."""
    return [row[1] for row in json.loads(reply)["data"][0]
            if "sleep" in row[0].split(":") and row[3] == "block"]


def playing(sink_inputs):
    return "Corked: no" in sink_inputs


def reasons(on_usb):
    """Why the phone must stay awake right now; empty means it may sleep."""
    checks = [
        ("screen", lambda: int(read("/sys/class/leds/lcd-backlight/brightness")) > 0),
        ("power", lambda: not on_usb and any(
            read(f"/sys/class/power_supply/{name}/online") != "0" for name in ("usb", "ac"))),
        ("audio-device", lambda: any(
            "state: RUNNING" in read(p) for p in glob.glob("/proc/asound/card*/pcm*/sub*/status"))),
        ("playback", lambda: playing(run(
            "setpriv", "--reuid=32011", "--regid=32011", "--clear-groups",  # su floods the journal
            "env", "LC_ALL=C", "XDG_RUNTIME_DIR=/run/user/32011", "pactl", "list", "sink-inputs"))),
        ("app-request", lambda: sys_requests(run("repowerd-cli", "listsysrequests")) > 0),
        ("inhibitor", lambda: bool(sleep_blockers(run(
            "busctl", "--json=short", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager", "ListInhibitors")))),
    ]
    for name, check in checks:  # cheapest first, stop at the first reason
        try:
            if check():
                return [name]
        except Exception as error:  # fail safe: stay awake
            return [f"{name}-unknown: {error}"]
    return []


def suspend(still_idle):
    """False if something changed while the kernel made us wait."""
    # this read blocks while any wakeup source is active, possibly for hours
    count = read("/sys/power/wakeup_count")
    if not still_idle():
        return False
    # echoing the count back makes the kernel refuse if an event arrived since
    with open("/sys/power/wakeup_count", "w") as handle:
        handle.write(count)
    with open("/sys/power/state", "w") as handle:
        handle.write("mem")
    return True


def asleep_total():
    return time.clock_gettime(time.CLOCK_BOOTTIME) - time.clock_gettime(time.CLOCK_MONOTONIC)


def main(on_usb):
    quiet_since, last = None, None
    while True:
        time.sleep(STEP)
        why = reasons(on_usb)
        if why != last:
            print("awake:", why[0] if why else "nothing holds it", flush=True)
            last = why
        if why:
            quiet_since = None
            continue
        quiet_since = quiet_since or time.monotonic()
        if time.monotonic() - quiet_since < IDLE:
            continue
        before = asleep_total()
        try:
            slept = suspend(lambda: not reasons(on_usb))
        except OSError as error:
            print("suspend refused:", error, flush=True)
            slept = False
        if slept:
            try:
                woke_by = read("/sys/kernel/wakeup_reasons/last_resume_reason").replace("\n", "; ")
            except OSError:
                woke_by = "?"
            print(f"slept {asleep_total() - before:.1f}s battery="
                  f"{read('/sys/class/power_supply/battery/capacity')}% woke by: {woke_by}", flush=True)
        quiet_since, last = None, None


if __name__ == "__main__":
    main("--on-usb" in sys.argv[1:])
