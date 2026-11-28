#!/usr/bin/env python3
"""Flashlight for rosemary (root): the quick toggle writes 1/0, we drive the LEDs.

ayatana-indicator-power can only write a value to a file or use an AIDL camera
HAL (this HAL is HIDL), and the driver's sysfs nodes light nothing. So the
indicator writes into a FIFO and this service turns it into the ioctls of
MediaTek's /dev/flashlight. Usage: torch-bridge.py FIFO USER
"""
import os
import signal
import stat
import struct
import sys

DUTY = 6  # a torch level; the driver treats high levels as camera flash


def ioc(direction, number):
    return direction << 30 | 4 << 16 | ord("S") << 8 | number


SET_DRIVER, SET_TIMEOUT, SET_DUTY, SET_ONOFF = ioc(3, 30), ioc(2, 100), ioc(2, 110), ioc(2, 115)


def wanted(data):
    """Last command in what was read: True, False, or None if there is none."""
    for byte in reversed(data):
        if byte in b"01":
            return byte == ord("1")
    return None


def call(fd, command, value):
    import fcntl

    # the driver acts only once both channels (ct 1 and 2) have been told
    for ct in (1, 2):
        fcntl.ioctl(fd, command, struct.pack("iii", 1, ct, value))


def on():
    fd = os.open("/dev/flashlight", os.O_RDWR)
    try:
        call(fd, SET_DRIVER, 1)
        call(fd, SET_TIMEOUT, 0)
        call(fd, SET_DUTY, DUTY)
        call(fd, SET_ONOFF, 1)
    except OSError:
        os.close(fd)
        raise
    return fd


def off(fd):
    try:
        call(fd, SET_ONOFF, 0)
        call(fd, SET_DRIVER, 0)
    finally:
        os.close(fd)  # closing also turns the light off


def main(path, user):
    import pwd

    directory = os.path.dirname(path)
    os.makedirs(directory, mode=0o755, exist_ok=True)  # root-owned, in /run
    if not (os.path.exists(path) and stat.S_ISFIFO(os.lstat(path).st_mode)):
        os.mkfifo(path, 0o600)
    os.chown(path, pwd.getpwnam(user).pw_uid, -1)
    fifo = os.open(path, os.O_RDWR)  # read-write: no end of file between writers
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    light = None
    try:
        while True:
            state = wanted(os.read(fifo, 64))
            try:
                if state and light is None:
                    light = on()
                elif state is False and light is not None:
                    fd, light = light, None
                    off(fd)
            except OSError as error:
                print("torch:", error, flush=True)
    finally:
        if light is not None:
            off(light)


if __name__ == "__main__":
    main(*sys.argv[1:3])
