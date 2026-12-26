#!/usr/bin/env python3
"""Fold unrolled code in a source written by disasm.py into REPT ... ENDR.

usage: rept.py <source.s> [...]        (the files are changed in place)

A block of instructions that is repeated at least four times without a label or
a comment in between was a REPT in the original source, too.  The assembler
makes the same bytes of it.

A comment that stands behind a label and again behind the data that follows is
written only once.
"""
import re
import sys

MAXBLOCK, MINREPS, MINLINES = 40, 4, 12


def code(line):
    """The instruction on this line without its comment, or None."""
    m = re.match(r"\t([a-z][a-z0-9.]*)(?:\t([^;]*?))?\s*(;.*)?$", line)
    if not m or m.group(1)[:3] in ("dc.", "dcb", "ds.", "inc", "end"):
        return None
    return m.group(1), m.group(2) or ""


def fold(lines):
    lines = list(lines)
    for k in range(1, len(lines)):
        label, data = lines[k - 1].partition(";"), lines[k].partition(";")
        if label[2] and label[2] == data[2] and label[0].strip().endswith(":"):
            lines[k] = data[0].rstrip()
    out, i = [], 0
    ins = [code(l) for l in lines]
    while i < len(lines):
        best = None
        if ins[i]:
            for n in range(1, MAXBLOCK + 1):
                block = ins[i:i + n]
                if len(block) < n or None in block:
                    break
                r = 1
                while ins[i + r * n:i + r * n + n] == block and not any(
                        ";" in l for l in lines[i + r * n:i + r * n + n]):
                    r += 1
                if r >= MINREPS and r * n >= MINLINES:
                    best = n, r
                    break
        if best:
            n, r = best
            out += ["\tREPT\t%d" % r] + lines[i:i + n] + ["\tENDR"]
            i += n * r
        else:
            out.append(lines[i])
            i += 1
    return out


if __name__ == "__main__":
    for name in sys.argv[1:]:
        with open(name, encoding="latin-1", newline="") as f:
            text = f.read()
        new = "\n".join(fold(text.split("\n")))
        if new != text:
            with open(name, "w", encoding="latin-1", newline="") as f:
                f.write(new)
