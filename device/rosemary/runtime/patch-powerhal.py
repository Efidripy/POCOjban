#!/usr/bin/env python3
"""Write a copy of the vendor libpowerhal.so with its busy loop put to sleep.

The mtkScnHandler thread polls the frame rate through fpsgo, which this kernel
does not have, so the call returns at once and the thread eats one core. The two
instructions that call the poll become sleep(3600). Usage: SOURCE DESTINATION.
"""
import hashlib
import sys

SHA256 = "0ae4d1135cb4cab6359cb0bf4b5ddc8cd3117aee17d00482b34110b1f7a04713"
OFFSET = 0x2EAD4
OLD = bytes.fromhex("e00313aa" "86450094")  # mov x0, x19; bl checkFPSupdate
NEW = bytes.fromhex("00c28152" "9a450094")  # mov w0, #3600; bl sleep


def patch(data):
    if hashlib.sha256(data).hexdigest() != SHA256 or data[OFFSET:OFFSET + 8] != OLD:
        raise ValueError("unknown libpowerhal.so, not patching")
    return data[:OFFSET] + NEW + data[OFFSET + 8:]


if __name__ == "__main__":
    with open(sys.argv[1], "rb") as source:
        patched = patch(source.read())
    with open(sys.argv[2], "wb") as destination:
        destination.write(patched)
