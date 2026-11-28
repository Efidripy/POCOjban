#!/usr/bin/env python3
"""Make speakerphone calls audible: route the modem straight to the DAC.

For the loudspeaker the MediaTek HAL expects the AP to take the modem downlink,
process it and play it through DL4. That processing stays silent here, so the
speaker path (MD1_TO_CAPTURE6) gets the direct route the earpiece path uses.
No AP-side speaker processing or echo reference through DL4.
Usage: patch-audio-device.py ORIGINAL PATCHED
"""
import re
import sys

BLOCK = re.compile(r'<path name="MD1_TO_CAPTURE6" value="turn(?:on|off)">.*?</path>', re.S)
VIA_DL4 = re.compile(r'(name="ADDA_DL_CH[1-4] )DL4_CH[12](")')


def patch(text):
    changed = []

    def direct(block):
        new, count = VIA_DL4.subn(r"\1PCM_2_CAP_CH1\2", block.group(0))
        changed.append(count)
        return new

    out = BLOCK.sub(direct, text)
    if changed != [4, 4]:  # turnon and turnoff, four DAC channels each
        raise ValueError("unexpected audio_device.xml: %s" % changed)
    return out


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8", newline="") as source:
        patched = patch(source.read())
    with open(sys.argv[2], "w", encoding="utf-8", newline="") as target:
        target.write(patched)
