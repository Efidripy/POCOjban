#!/usr/bin/env python3
"""Let pcm_open pass stop_threshold -1 to the kernel as "never stop".

The MediaTek HAL opens its voice-call PCM with stop_threshold -1. In a 64-bit
process libtinyalsa zero-extends it to 4294967295, below the kernel's ring
boundary, so the kernel refuses to start the empty playback stream (EPIPE) and a
call is silent. Sign-extend instead: -1 stays "infinite", smaller values are
unchanged. Usage: patch-tinyalsa.py ORIGINAL PATCHED
"""
import sys

# aarch64, in pcm_open: ldr w8,[x20,#24]; cbz w8,.+12 -> ldrsw x8,[x20,#24]; cbz w8,.+12
OLD = bytes.fromhex("881a40b9" "68000034")
NEW = bytes.fromhex("881a80b9" "68000034")


def patch(data):
    if data[:6] != b"\x7fELF\x02\x01":
        raise ValueError("not a 64-bit little-endian ELF")
    if data.count(OLD) != 1:
        raise ValueError("unexpected libtinyalsa build")
    return data.replace(OLD, NEW)


if __name__ == "__main__":
    with open(sys.argv[1], "rb") as source:
        patched = patch(source.read())
    with open(sys.argv[2], "wb") as target:
        target.write(patched)
