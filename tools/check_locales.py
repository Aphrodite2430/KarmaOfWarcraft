#!/usr/bin/env python3
"""Checks that Locales/itIT.lua translates every string of the addon.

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

text = open("Locales/itIT.lua", encoding="utf-8").read()
have = {m.group(1) for m in re.finditer(r'^L\["((?:[^"\\]|\\.)*)"\] =', text, re.M)}

missing = sorted(src - have)
unused = sorted(have - src)
if unused:
    print("Translations with no matching string in the code (%d):" % len(unused))
    for s in unused:
        print("  ", s)
if missing:
    print("Strings without an Italian translation (%d):" % len(missing))
    for s in missing:
        print("  ", s)
    sys.exit(1)
print("OK: %d strings, all translated." % len(src))
