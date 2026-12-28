#!/usr/bin/env python3
"""Posts the announcement of a new version in a Discord channel, through a webhook.

Used by the Release workflow (.github/workflows/release.yml) after the package is published. Needs no bot and nothing
installed: only the Python 3 standard library. The webhook address is a secret (DISCORD_RELEASE_WEBHOOK in the GitHub
settings); without it the step is skipped. It never prints the address.

The text comes from docs/announce/<version>.md if that file exists (a short note written for testers), otherwise from
the section of CHANGELOG.md of that version. Markdown is adapted for Discord: headings become bold lines and
list items start with a bullet character.

Usage:
    python tools/discord_announce.py --version 0.29.4 --tag 0.29.4-beta --print     # show the message, send nothing
    DISCORD_WEBHOOK=... python tools/discord_announce.py --version 0.29.4 --tag 0.29.4-beta
"""
import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request

REPO = "Aphrodite2430/KarmaOfWarcraft"
CURSEFORGE = "https://www.curseforge.com/wow/addons/karma-of-warcraft/files"
LIMIT = 3500          # characters of the description (an embed allows 4096)


def section(changelog, version):
    """The lines of '## <version>' up to the next '## ' heading."""
    out, on = [], False
    for line in changelog.splitlines():
        if line.startswith("## "):
            if on:
                break
            on = line[3:].strip().split()[0] == version
            continue
        if on:
            out.append(line)
    return "\n".join(out).strip()


def for_discord(md):
    """Headings -> bold lines, '- ' items -> bullets, wrapped lines joined to their item."""
    lines = []
    for raw in md.splitlines():
        line = raw.rstrip()
        m = re.match(r"^#{1,6}\s+(.*)$", line)
        if m:
            if lines and lines[-1] != "":
                lines.append("")
            lines.append("**%s**" % m.group(1).strip("*"))
        elif re.match(r"^\s*[-*]\s+", line):
            lines.append("• " + re.sub(r"^\s*[-*]\s+", "", line))
        elif line.startswith("  ") and lines and lines[-1].startswith("• "):
            lines[-1] += " " + line.strip()                   # the wrapped end of an item
        else:
            lines.append(line.strip())
    text = "\n".join(lines)
    return re.sub(r"\n{3,}", "\n\n", text).strip()


def build(version, tag, root):
    path = os.path.join(root, "docs", "announce", version + ".md")
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            body = f.read()
    else:
        with open(os.path.join(root, "CHANGELOG.md"), encoding="utf-8") as f:
            body = section(f.read(), version)
    if not body.strip():
        return None
    text = for_discord(body)
    release = "https://github.com/%s/releases/tag/%s" % (REPO, tag)
    if len(text) > LIMIT:
        cut = text[:LIMIT].rsplit("\n", 1)[0]
        text = cut + "\n…\nThe full list is in the release notes: " + release
    kind = " beta" if "beta" in tag else (" alpha" if "alpha" in tag else "")
    return {
        "allowed_mentions": {"parse": []},                       # an announcement never pings anybody
        "embeds": [{
            "title": "Karma of Warcraft %s%s" % (version, kind),
            "url": release,
            "description": text,
            "color": 0xF1C40F,
            "footer": {"text": "Update with the CurseForge app (WoW: Forever)"},
        }],
    }


def send(url, payload):
    req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), method="POST", headers={
        "Content-Type": "application/json",
        "User-Agent": "KarmaOfWarcraftRelease (https://github.com/%s)" % REPO})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.status


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--version", required=True, help="addon version, for example 0.29.4")
    ap.add_argument("--tag", required=True, help="release tag, for example 0.29.4-beta")
    ap.add_argument("--root", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    ap.add_argument("--print", action="store_true", help="show the message and send nothing")
    a = ap.parse_args()
    payload = build(a.version, a.tag, a.root)
    if payload is None:
        print("No announcement text for version %s (no docs/announce/%s.md and no CHANGELOG section): nothing sent."
              % (a.version, a.version))
        return 0
    if a.print:
        print(payload["embeds"][0]["title"] + "\n\n" + payload["embeds"][0]["description"])
        return 0
    url = os.environ.get("DISCORD_WEBHOOK", "").strip()
    if not url:
        print("DISCORD_WEBHOOK is not set: announcement skipped.")
        return 0
    try:
        status = send(url, payload)
    except urllib.error.HTTPError as e:
        print("Discord answered %s: %s" % (e.code, e.read().decode("utf-8", "replace")[:300]))   # the address is not printed
        return 1
    except Exception as e:                                       # network problem: never print the request
        print("Could not reach Discord: %s" % type(e).__name__)
        return 1
    print("Announcement sent (%s)." % status)
    return 0


if __name__ == "__main__":
    sys.exit(main())
