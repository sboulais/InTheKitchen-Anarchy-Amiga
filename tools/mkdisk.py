#!/usr/bin/env python3
"""Build the "In The Kitchen" disk from the sources and compare it with the
original disk image.

usage: mkdisk.py                assemble all programs with vasmm68k_mot, then
                                src/Disk.s, which puts them on the disk. Writes
                                build/Anarchy-InTheKitchen.adf and compares it
                                with Anarchy-InTheKitchen.adf
       mkdisk.py --regenerate   FIRST write src/ and data/ again from the
                                original disk and tools/maps/ (this destroys
                                manual changes; Disk.s and Hardware.i are
                                written by hand and kept)

The sources are always assembled with "vasmm68k_mot -Fbin -devpac": the Devpac
mode of vasm, which also turns off all optimisations.  vasmm68k_mot is looked
for in the PATH, or given by the environment variable VASM.
"""
import concurrent.futures
import hashlib
import os
import re
import shutil
import struct
import subprocess
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
ADF = "Anarchy-InTheKitchen.adf"
TRACK = 11 * 512
DISK_SIZE = 160 * TRACK

# source, load address, first track (None: not a file of the disk)
PROGRAMS = [
    ("BootBlock", 0x7000, None), ("LoadLoader", 0x60000, 1), ("Loader", 0x400, 2),
    ("LoaderPic", 0x60000, 4), ("WriterI", 0x60000, 6), ("ZoomLogo", 0x40000, 40),
    ("OldWriterI", 0x60000, 42), ("TitlePic", 0x40000, 43), ("WriterII", 0x60000, 55),
    ("SyreVektor", 0x40000, 56), ("BlendVectorI", 0x60000, 58), ("PerspScroll", 0x40000, 60),
    ("DottyQuack", 0x6A000, 73), ("OneBplVector", 0x30000, 76), ("Bobby", 0x70000, 78),
    ("TwoBplVector", 0x40000, 80), ("OverscanGlenz", 0x60000, 82), ("FunkyGed", 0x40000, 83),
    ("SphereTrans", 0x60000, 92), ("BlendVectorII", 0x40000, 95), ("ScratchIt", 0x60000, 97),
    ("EndScroll", 0x40000, 109), ("SecretPart2", 0x20000, 111), ("SecretPart1", 0x20000, 115),
    ("EndPic", 0x60000, 121), ("SecretIntro", 0x30000, None),
]
DATA_FILES = [("Music", 19, "data/InTheKitchen.cmf"), ("HaltMessages", 125, "data/HaltMessages.raw")]


def path(name):
    return os.path.join(ROOT, name)


def read(name):
    with open(path(name), "rb") as f:
        return f.read()


def write(name, data):
    os.makedirs(os.path.dirname(path(name)), exist_ok=True)
    with open(path(name), "wb") as f:
        f.write(data)


def boot_checksum(block):
    """The AmigaDOS boot block checksum: sum with carry, inverted."""
    s = 0
    for i in range(0, 1024, 4):
        if i != 4:
            s += struct.unpack_from(">I", block, i)[0]
            s = (s & 0xFFFFFFFF) + (s >> 32)
    return ~s & 0xFFFFFFFF


def decrunch(d):
    """Crunch-Mania (CrM!): the same as Decrunch in src/SecretPart2.s."""
    assert d[:4] == b"CrM!"
    length, crunched = struct.unpack_from(">II", d, 6)
    end = 14 + crunched
    left = struct.unpack_from(">H", d, end - 2)[0]
    # one big number, the bits are taken from the low end
    first = struct.unpack_from(">I", d, end - 6)[0] >> (16 - left)
    stream = int.from_bytes(b"".join(d[i:i + 2] for i in range(14, end - 6, 2)), "big")
    stream = (stream << (16 + left)) | first
    pos = 0

    def bits(n):
        nonlocal pos
        pos += n
        return (stream >> (pos - n)) & ((1 << n) - 1)

    out, a = bytearray(length), length
    while a > 0:
        literal = None
        if bits(1):
            literal = 1
        else:
            for n, base in ((1, 2), (2, 4), (4, 8)):
                if not bits(1):
                    n = bits(n) + base
                    break
            else:
                n = bits(8) + 24
            if n == 23:                         # no string: many plain bytes
                literal = 15 + (bits(5) if bits(1) else bits(14))
            elif n > 23:
                n -= 1
        if literal:
            for _ in range(literal):
                a -= 1
                out[a] = bits(8)
        else:
            if not bits(1):
                offset = bits(9) + 0x20
            elif not bits(1):
                offset = bits(5)
            else:
                offset = bits(14) + 0x220
            for _ in range(n):
                a -= 1
                out[a] = out[a + offset]
    return bytes(out)


def assemble(name, output=None):
    vasm = os.environ.get("VASM") or shutil.which("vasmm68k_mot")
    if not vasm:
        raise SystemExit("vasmm68k_mot not found: put it in the PATH or set VASM")
    r = subprocess.run([vasm, "-quiet", "-Fbin", "-devpac", "-o", output or "build/%s.bin" % name,
                        "src/%s.s" % name], cwd=ROOT, stdin=subprocess.DEVNULL,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode or "error" in r.stdout:
        raise SystemExit("%s.s\n%s" % (name, r.stdout))
    return name


def disk_file(adf, track):
    """A file of the disk: its data, and what is left behind it."""
    head = adf[track * TRACK:track * TRACK + 512]
    length = struct.unpack_from(">I", head, 24)[0]
    tracks = head[28:].split(b"\0")[0]
    start = track * TRACK + 512
    return adf[start:start + length], adf[start + length:(tracks[-1] + 1) * TRACK].rstrip(b"\0")


def regenerate():
    adf = read(ADF)
    for name, track, output in DATA_FILES:
        data, rest = disk_file(adf, track)
        write(output, data)
        write("data/leftovers/%s.raw" % name, rest)
    logo = adf[7 * TRACK:19 * TRACK]
    write("data/leftovers/IridonLogo.raw", logo[:0x10000])
    write("data/leftovers/IridonLogoEnd.raw", logo[0x10000:].rstrip(b"\0"))
    for name, org, track in PROGRAMS:
        if name == "BootBlock":
            data = adf[:1024]
        elif name == "SecretIntro":
            data = decrunch(disk_file(adf, 111)[0][0x11A:])
        else:
            data, rest = disk_file(adf, track)
            write("data/leftovers/%s.raw" % name, rest)
        binary = "build/original/%s.bin" % name
        write(binary, data)
        mapname = "tools/maps/%s.map" % ("boot" if name == "BootBlock" else name.lower())
        run = lambda *a: subprocess.run([sys.executable, *a], cwd=ROOT, check=True,
                                        stdout=subprocess.DEVNULL)
        run("tools/disasm.py", binary, "%x" % org, mapname, ".")
        with open(path(mapname)) as f:
            files = re.findall(r"^(?:output|file \S+) (\S+)", f.read(), re.M)
        run("tools/rept.py", *files)
        print("%-16s %6d bytes" % (name, len(data)))


def build():
    os.makedirs(path("build"), exist_ok=True)
    names = [p[0] for p in PROGRAMS]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for name in pool.map(assemble, names):
            print("%-16s %6d bytes" % (name, os.path.getsize(path("build/%s.bin" % name))))
    boot = read("build/BootBlock.bin")
    if len(boot) != 1024 or struct.unpack_from(">I", boot, 4)[0] != boot_checksum(boot):
        raise SystemExit("BootBlock.s: Checksum must be $%08x" % boot_checksum(boot))
    if decrunch(read("data/SecretIntro.crm")) != read("build/SecretIntro.bin"):
        print("note: SecretIntro.s is not the program in data/SecretIntro.crm")
    assemble("Disk", "build/" + ADF)
    disk = read("build/" + ADF)
    print("\nbuild/%s  %d bytes  md5 %s" % (ADF, len(disk), hashlib.md5(disk).hexdigest()))
    if len(disk) != DISK_SIZE:
        raise SystemExit("this is not the size of a disk (%d)" % DISK_SIZE)
    if not os.path.exists(path(ADF)):
        return
    original = read(ADF)
    if disk == original:
        print("IDENTICAL to the original disk")
        return
    bad = [i for i in range(DISK_SIZE) if disk[i] != original[i]]
    raise SystemExit("%d bytes are different, the first one at $%x (track %d, offset $%x)" % (
        len(bad), bad[0], bad[0] // TRACK, bad[0] % TRACK))


if __name__ == "__main__":
    if "--regenerate" in sys.argv[1:]:
        regenerate()
    build()
