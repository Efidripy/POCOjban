#!/usr/bin/env python3
"""Make AudioSystem::get_audio_flinger() return null in a 32-bit libaudioclient.so.

Ubuntu Touch runs no AudioFlinger, so the stock function waits forever and video
recording hangs in camera_service. Same effect as Halium/hybris-patches PR 84
(halium-11). Usage: patch-audioclient.py ORIGINAL PATCHED
"""
import struct
import sys

SYMBOL = b"_ZN7android11AudioSystem17get_audio_flingerEv"
# Thumb: movs r1,#0; str r1,[r0]; bx lr  (r0 = where the empty sp<> is returned)
RETURN_NULL = bytes.fromhex("002101607047")


def patch(data):
    if data[:6] != b"\x7fELF\x01\x01" or struct.unpack_from("<H", data, 18)[0] != 40:
        raise ValueError("not a 32-bit ARM ELF")
    phoff, shoff = struct.unpack_from("<II", data, 28)
    phentsize, phnum, shentsize, shnum = struct.unpack_from("<HHHH", data, 42)
    sections = [struct.unpack_from("<10I", data, shoff + i * shentsize) for i in range(shnum)]
    found = None
    for section in sections:
        if section[1] != 11:  # SHT_DYNSYM
            continue
        _, _, _, _, offset, size, link, _, _, entsize = section
        strings = sections[link][4]
        for at in range(offset, offset + size, entsize):
            name, value, length = struct.unpack_from("<III", data, at)
            end = data.index(b"\0", strings + name)
            if data[strings + name:end] == SYMBOL and value:
                found = value, length
    if not found:
        raise ValueError("get_audio_flinger not found")
    value, length = found
    if not value & 1 or length < len(RETURN_NULL):
        raise ValueError("unexpected function: not Thumb or too short")
    address = value & ~1
    for i in range(phnum):
        kind, offset, vaddr, _, filesz = struct.unpack_from("<5I", data, phoff + i * phentsize)
        if kind == 1 and vaddr <= address < vaddr + filesz:
            at = offset + address - vaddr
            return data[:at] + RETURN_NULL + data[at + len(RETURN_NULL):]
    raise ValueError("function outside loadable segments")


if __name__ == "__main__":
    with open(sys.argv[1], "rb") as source:
        patched = patch(source.read())
    with open(sys.argv[2], "wb") as target:
        target.write(patched)
