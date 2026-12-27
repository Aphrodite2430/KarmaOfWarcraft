#!/usr/bin/env python3
"""Checks that every Locales/<code>.lua translates every string of the addon.

Run from the repository root:  python3 tools/check_locales.py
Exit code 1 if a string is missing a translation (unused translations are only listed).
"""
import glob
import re
import sys

src = set()
for path in glob.glob("*.lua"):
    for line in open(path, encoding="utf-8"):
        if line.lstrip().startswith("--"):
            continue                                   # comments are not strings of the addon
        for m in re.finditer(r'L\["((?:[^"\\]|\\.)*)"\]', line):
            src.add(m.group(1))
        for m in re.finditer(r'key = "((?:[^"\\]|\\.)*)"', line):
            src.add(m.group(1))

failed = False
for path in sorted(glob.glob("Locales/*.lua")):
    code = path.split("/")[-1][:-4]
    if code == "Locales":
        continue
    text = open(path, encoding="utf-8").read()
    have = {m.group(1) for m in re.finditer(r'^L\["((?:[^"\\]|\\.)*)"\] =', text, re.M)}
    missing = sorted(src - have)
    unused = sorted(have - src)
    if unused:
        print("%s: translations with no matching string in the code (%d):" % (code, len(unused)))
        for t in unused:
            print("  ", t)
    if missing:
        failed = True
        print("%s: strings without a translation (%d):" % (code, len(missing)))
        for t in missing:
            print("  ", t)
    else:
        print("OK %s: %d strings, all translated." % (code, len(src)))
sys.exit(1 if failed else 0)
