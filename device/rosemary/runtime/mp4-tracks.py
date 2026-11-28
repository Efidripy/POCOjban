#!/usr/bin/env python3
"""Print each track of MP4 files as [kind, seconds, samples]; reads metadata only."""
import struct, sys, os
def boxes(f, start, end):
    at = start
    while at + 8 <= end:
        f.seek(at); size, kind = struct.unpack(">I4s", f.read(8)); head = 8
        if size == 1: size = struct.unpack(">Q", f.read(8))[0]; head = 16
        if size == 0: size = end - at
        if size < head: return
        yield kind, at + head, at + size
        at += size
def walk(f, s, e, out):
    for kind, a, b in boxes(f, s, e):
        if kind in (b"moov", b"trak", b"mdia", b"minf", b"stbl"): walk(f, a, b, out)
        elif kind == b"hdlr": f.seek(a + 8); out.append([f.read(4).decode(), 0, 0])
        elif kind == b"mdhd":
            f.seek(a); v = f.read(1)[0]; f.seek(a + (20 if v else 12))
            scale = struct.unpack(">I", f.read(4))[0]; dur = struct.unpack(">Q" if v else ">I", f.read(8 if v else 4))[0]
            out.append(["pending", dur / scale, 0])
        elif kind == b"stsz": f.seek(a + 8); out.append(["count", struct.unpack(">I", f.read(4))[0], 0])
for p in sys.argv[1:]:
    out = []
    with open(p, "rb") as f: walk(f, 0, os.path.getsize(p), out)
    tracks = []; dur = None
    for k, v, _ in out:
        if k == "pending": dur = v
        elif k == "count": tracks[-1].append(v)
        elif k in ("vide", "soun"): tracks.append([k, round(dur or 0, 2)])
    print(os.path.basename(p)[-12:], tracks)
