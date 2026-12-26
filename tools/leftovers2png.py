#!/usr/bin/env python3
"""Make PNGs of data/leftovers/*.raw, the memory remains of the disk.

usage: leftovers2png.py [<output directory>]      (default: docs/leftovers)

NAME.png            the whole file as one bitplane, one bit = one dot. Most of
                    these files are NOT pictures but structures, pointers and
                    text, so expect noise with a pattern. Rows of 100 bytes
                    where the file is full of the copy program's gadgets: each
                    of them takes 100 bytes, so they line up.
NAME-WHAT.png       the parts that really are graphics, in their own format
"""
import glob
import os
import sys

from planar2png import convert

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GREY4 = [0x000, 0x555, 0xAAA, 0xFFF]

# files with the gadgets of the copy program: 100 bytes per row
GADGETS = {"BlendVectorI", "BlendVectorII", "FunkyGed", "HaltMessages", "LoadLoader", "OldWriterI",
           "OneBplVector", "PerspScroll", "SyreVektor", "TitlePic", "TwoBplVector", "WriterII",
           "ZoomLogo"}

# file, what, start, empty bytes in front, row bytes of a plane, planes, zoom, palette
GRAPHICS = [
    ("IridonLogo", "picture", 0, 64, 80, 2, 1, GREY4),      # lines 102-511 of 640x512
    ("DottyQuack", "perspscroll-font", 4962, 0, 40, 3, 4, None),
    ("ScratchIt", "matilde", 4972, 0, 44, 1, 4, None),
]

# The font is 192 characters of 8 dots side by side (ASCII 32-127 and 160-255);
# only the four top lines of it are left, and the fourth is not complete.
FONT, FONT_START, FONT_CHARS, FONT_LINES = "WriterI", 1476, 192, 4


def zoomed(raw, row, planes, zoom):
    """Fill the last line up with zeros and make every dot zoom x zoom dots."""
    raw += bytes(-len(raw) % (row * planes))
    if zoom == 1:
        return raw
    out = bytearray()
    for y in range(0, len(raw), row * planes):
        line = b""
        for p in range(planes):
            bits = "".join("{:08b}".format(b) for b in raw[y + p * row:y + (p + 1) * row])
            line += int("".join(c * zoom for c in bits), 2).to_bytes(row * zoom, "big")
        out += line * zoom
    return bytes(out)


def save(name, raw, row, planes=1, zoom=1, palette=None):
    with open(name, "wb") as f:
        f.write(convert(zoomed(raw, row, planes, zoom), row * 8 * zoom, planes, palette))
    print(os.path.relpath(name, ROOT))


def font_sheet(raw, per_row=32):
    """The characters in rows of 32, with four empty lines for the lost half."""
    raw = raw.ljust(FONT_CHARS * FONT_LINES, b"\0")
    out = b""
    for first in range(0, FONT_CHARS, per_row):
        for y in range(FONT_LINES):
            out += raw[y * FONT_CHARS + first:y * FONT_CHARS + first + per_row]
        out += bytes(per_row * 4)
    return out


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "leftovers")
    os.makedirs(out, exist_ok=True)
    data = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "leftovers", "*.raw"))):
        name = os.path.basename(path)[:-4]
        with open(path, "rb") as f:
            data[name] = f.read()
        if name == "IridonLogo":
            continue                    # nothing but a picture, see GRAPHICS
        if name in GADGETS:
            save(os.path.join(out, name + ".png"), data[name], 100)
        else:
            save(os.path.join(out, name + ".png"), data[name], 40, zoom=2)
    for name, what, start, pad, row, planes, zoom, palette in GRAPHICS:
        save(os.path.join(out, "%s-%s.png" % (name, what)), bytes(pad) + data[name][start:],
             row, planes, zoom, palette)
    save(os.path.join(out, FONT + "-system-font.png"), font_sheet(data[FONT][FONT_START:]), 32, zoom=4)


if __name__ == "__main__":
    main()
