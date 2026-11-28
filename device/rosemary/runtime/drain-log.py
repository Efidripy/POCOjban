#!/usr/bin/env python3
"""Log the battery once a minute, and right after every resume (root).

Time spent suspended counts: the phone cannot run this while asleep, so a line
appears as soon as it wakes. Usage: drain-log.py FILE; stop by stopping the unit.
"""
import sys
import time

BATTERY = "/sys/class/power_supply/battery"


def read(path):
    try:
        with open(path) as handle:
            return handle.read().strip()
    except OSError:
        return "?"


def main(path):
    last = None
    while True:
        now = time.clock_gettime(time.CLOCK_BOOTTIME)  # includes suspend
        if last is None or now - last >= 60:
            last = now
            asleep = now - time.clock_gettime(time.CLOCK_MONOTONIC)
            values = {name: read(f"{BATTERY}/{name}") for name in
                      ("capacity", "charge_counter", "current_now", "voltage_now", "status", "temp")}
            values["usb"] = read("/sys/class/power_supply/usb/online")
            values["screen"] = read("/sys/class/leds/lcd-backlight/brightness")
            line = f"{time.strftime('%F %T')} boot={now:.0f} asleep={asleep:.0f} " + \
                " ".join(f"{key}={value}" for key, value in values.items())
            with open(path, "a") as handle:
                handle.write(line + "\n")
        time.sleep(5)


if __name__ == "__main__":
    main(sys.argv[1])
