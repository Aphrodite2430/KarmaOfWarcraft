#!/usr/bin/env python3
"""Builds a zip for manual installation, without the packager (and so without the libraries).

    python3 tools/build_zip.py            ->  KarmaOfWarcraft-<version>.zip in the current folder

The game then uses the libraries of other installed addons or the addon's own minimap button.
Releases for CurseForge and GitHub are built by the packager (see docs/RELEASING.md) and do include the libraries.
"""
import os
import re
import sys
import zipfile

SKIP_DIRS = {".git", ".github", ".release", "branding", "docs", "tools", "tests", "Libs"}
SKIP_FILES = {"README.md", ".pkgmeta", ".gitignore"}

toc = open("KarmaOfWarcraft.toc", encoding="utf-8").read()
version = re.search(r"^## Version:\s*(\S+)", toc, re.M).group(1)
out = "KarmaOfWarcraft-%s.zip" % version
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk("."):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for name in sorted(files):
            if name in SKIP_FILES or name.endswith(".zip"):
                continue
            path = os.path.join(root, name)
            z.write(path, os.path.join("KarmaOfWarcraft", os.path.relpath(path, ".")))
print("Written", out)
sys.exit(0)
