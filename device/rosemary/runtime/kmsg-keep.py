#!/usr/bin/env python3
"""Save the kernel log to disk as it happens (root): kmsg-keep.py DIRECTORY.

journald runs with ReadKMsg=no and pstore stayed empty after hardware resets, so
nothing told why the phone restarted. One file per boot, synced at most once a
second; an "alive" line every 10 s shows when the phone died. The logs may hold
identifiers: root only, never copy them into the repository.
"""
import os
import re
import select
import sys
import time

LIMIT = 4 << 20  # per file; the boot also keeps one previous part
BOOTS = 6
# camera drivers print thousands of lines a second and would push the rest out
SPAM = re.compile(r"\s*\[(ISP|FDVT|RSC|DIP|CAM|MFB|DPE|WPE)\w*\]")


def entry(record):
    """A /dev/kmsg record "prio,seq,usec,flags;message" -> one line, or None."""
    head, _, rest = record.partition(";")
    message = rest.split("\n", 1)[0]
    if SPAM.match(message):
        return None
    return "%.6f %s\n" % (int(head.split(",")[2]) / 1e6, message)


class Log:
    def __init__(self, directory, boot, limit=LIMIT, boots=BOOTS):
        os.makedirs(directory, 0o700, exist_ok=True)
        self.path = os.path.join(directory, "kmsg-%s.log" % boot)
        self.limit = limit
        old = sorted((f for f in os.scandir(directory)
                      if f.name.startswith("kmsg-") and boot not in f.name),
                     key=lambda f: f.stat().st_mtime_ns, reverse=True)
        names = []  # newest boots first; a boot may have two parts
        for f in old:
            name = f.name.split(".")[0]
            names += [] if name in names else [name]
            if names.index(name) >= boots - 1:
                os.remove(f.path)
        self.open()

    def open(self):
        # O_BINARY only exists where the tests run on Windows
        self.fd = os.open(self.path, os.O_WRONLY | os.O_APPEND | os.O_CREAT | getattr(os, "O_BINARY", 0), 0o600)
        self.size = os.fstat(self.fd).st_size

    def write(self, line):
        data = line.encode("utf-8", "replace")
        if self.size + len(data) > self.limit:
            os.close(self.fd)
            os.replace(self.path, self.path + ".1")
            self.open()
        os.write(self.fd, data)
        self.size += len(data)


def main(directory):
    with open("/proc/sys/kernel/random/boot_id") as source:
        log = Log(directory, source.read()[:8])
    source = os.open("/dev/kmsg", os.O_RDONLY | os.O_NONBLOCK)
    log.write("start %s\n" % time.strftime("%F %T"))
    synced = beat = 0.0
    dirty = True
    while True:
        if select.select([source], [], [], 1)[0]:
            try:
                line = entry(os.read(source, 8192).decode("utf-8", "replace"))
            except BrokenPipeError:  # the ring buffer overtook us
                line = "lost records\n"
            if line:
                log.write(line)
                dirty = True
        now = time.monotonic()
        if now - beat >= 10:
            beat = now
            log.write("alive %.0f %s\n" % (now, time.strftime("%T")))
            dirty = True
        if dirty and now - synced >= 1:
            os.fdatasync(log.fd)
            synced, dirty = now, False


if __name__ == "__main__":
    main(sys.argv[1])
