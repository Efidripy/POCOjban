#!/usr/bin/env python3
"""Backtrace of the crashing thread from an aarch64 core file, without gdb.

Walks the x29 frame chain and names frames from the mapped ELF symbol tables.
Usage: core-backtrace.py CORE
"""
import bisect
import struct
import sys

PT_LOAD, PT_NOTE, NT_PRSTATUS, NT_FILE = 1, 4, 1, 0x46494C45


def phdrs(f):
    f.seek(0)
    h = f.read(64)
    assert h[:6] == b"\x7fELF\x02\x01", "not a 64-bit little-endian ELF"
    off, size, count = struct.unpack_from("<Q", h, 32)[0], *struct.unpack_from("<HH", h, 54)
    for i in range(count):
        f.seek(off + i * size)
        kind, _, offset, vaddr, _, filesz = struct.unpack("<IIQQQQ", f.read(40))
        yield kind, offset, vaddr, filesz


def parse_notes(data):
    pos = 0
    while pos + 12 <= len(data):
        namesz, descsz, kind = struct.unpack_from("<III", data, pos)
        pos += 12 + (namesz + 3 & ~3)
        yield kind, data[pos:pos + descsz]
        pos += descsz + 3 & ~3


def load_core(f):
    regs, files, loads = None, [], []
    for kind, offset, vaddr, filesz in phdrs(f):
        if kind == PT_LOAD:
            loads.append((vaddr, filesz, offset))
        elif kind == PT_NOTE:
            f.seek(offset)
            for note, desc in parse_notes(f.read(filesz)):
                if note == NT_PRSTATUS and regs is None:  # first one crashed
                    regs = struct.unpack_from("<34Q", desc, 112)
                elif note == NT_FILE:
                    count, page = struct.unpack_from("<QQ", desc)
                    names = desc[16 + count * 24:].split(b"\0")
                    for i in range(count):
                        start, end, pgoff = struct.unpack_from("<QQQ", desc, 16 + i * 24)
                        files.append((start, end, pgoff * page, names[i].decode()))
    return regs, files, loads


def symbols(path):
    """(first PT_LOAD vaddr bias, sorted [(value, name)]) of one library."""
    try:
        with open(path, "rb") as f:
            bias = next((v - o for k, o, v, _ in phdrs(f) if k == PT_LOAD), 0)
            f.seek(40)
            shoff = struct.unpack("<Q", f.read(8))[0]
            f.seek(58)
            size, count = struct.unpack("<HH", f.read(4))
            sections = []
            for i in range(count):
                f.seek(shoff + i * size)
                s = struct.unpack("<IIQQQQIIQQ", f.read(64))
                sections.append((s[1], s[4], s[5], s[6]))
            found = []
            for kind, offset, length, link in sections:
                if kind not in (2, 11):
                    continue
                f.seek(sections[link][1])
                strings = f.read(sections[link][2])
                f.seek(offset)
                table = f.read(length)
                for i in range(0, len(table) - 23, 24):
                    name, info, _, shndx, value, _ = struct.unpack_from("<IBBHQQ", table, i)
                    if info & 15 == 2 and shndx and value:
                        found.append((value, strings[name:strings.index(b"\0", name)].decode()))
            return bias, sorted(set(found))
    except (OSError, AssertionError, ValueError, struct.error, IndexError):
        return 0, []


def describe(addr, files, cache):
    for start, end, offset, path in files:
        if start <= addr < end:
            base = min(s - o for s, _, o, p in files if p == path)
            if path not in cache:
                cache[path] = symbols(path)
            bias, syms = cache[path]
            rel = addr - base + bias
            i = bisect.bisect_right(syms, (rel, "\x7f")) - 1
            name = f"{syms[i][1]}+0x{rel - syms[i][0]:x}" if i >= 0 else "?"
            return f"{path.rsplit('/', 1)[-1]} 0x{rel:x} {name}"
    return f"0x{addr:x} (anonymous)"


def main(path):
    with open(path, "rb") as f:
        regs, files, loads = load_core(f)

        def read64(addr):
            for vaddr, filesz, offset in loads:
                if vaddr <= addr <= vaddr + filesz - 8:
                    f.seek(offset + addr - vaddr)
                    return struct.unpack("<Q", f.read(8))[0]
            return None

        if regs is None:
            sys.exit("no NT_PRSTATUS note in core")
        cache = {}
        strip = lambda a: a & 0x0000FFFFFFFFFFFF  # drop pointer-auth bits
        frames = [regs[32], strip(regs[30])]  # pc, lr
        fp = regs[29]
        while fp and len(frames) < 40:
            nxt, ret = read64(fp), read64(fp + 8)
            if not ret:
                break
            frames.append(strip(ret))
            if nxt is None or nxt <= fp:
                break
            fp = nxt
        for n, addr in enumerate(frames):
            print(f"#{n:02} {describe(addr, files, cache)}"[:200])


if __name__ == "__main__":
    main(sys.argv[1])
