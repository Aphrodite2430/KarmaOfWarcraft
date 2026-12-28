# Text for the CurseForge project page

Copy these into the project's *Edit* page.

**Name:** Karma of Warcraft

**Summary** (short description, one line):
Player and guild reputation for WoW: Forever. Rate the players you group with and see their karma in tooltips, the Group Finder and a window of its own. Closed beta.

**Categories:** pick the ones closest to *chat and communication* and *group and social* in the list CurseForge shows.

**Game version of the files:** WoW: Forever.

**Logo:** `branding/KarmaOfWarcraft_logo_512.png`

**Description** (paste as it is; it uses Markdown):

---

> **Closed beta.** Things will change, break and be removed. Please report problems on Discord (see the end).

**Karma of Warcraft** is a reputation system for players and guilds, made for WoW: Forever.

- Every character starts at **1000 karma**. After you play with someone you can leave a report in one of eight
  categories (from *Reliable* and *Helpful* to *Toxic*, *Ninja looting* and *Scam*), with an optional 50-character note.
- You see karma in the **unit tooltip**, in a **window** with the report history, in the **Group Finder** (group leaders, experimental)
  and in a warning when a low-karma player joins your group.
- **Quick rating:** when you leave a group, a small reminder offers to rate the players you played
  with, one after the other.
- **Guild karma**, with a second score that leaves out the reports written by members of the same guild.
- Reports **fade with time**: full weight for 3 months, half until 6, a quarter until a year, then nothing.
- A score built on very few reports is marked **low confidence**, and a tick or cross next to the number means that
  good and bad do not depend on colour alone.
- Eleven window styles: three everyday ones and eight festive ones (Lunar Festival, Love is in the Air, Noblegarden,
  Midsummer, Harvest Festival, Hallow's End, Winter Veil, Darkmoon Faire) that can follow the in-game festivals
  (off by default). English, Italian, French, German and Russian.

**How it works with other players.** Reports are shared with other users of the addon through a hidden chat channel,
one message at most per second. Only the author of a report can send it, and a report needs a recent group together,
level 15 and within 10 levels of the rated player, one new report per player and hour. The addon asks for your consent at the first start; until you answer nothing is shared. You can change it in the options or with `/karma sync on|off`.

**What is shared.** For each report: your character's name (the game adds it to every message), the name of the
rated character or guild, the category, the dates, your level, short hashes of your guild and of the rated player's
guild (not the names), your note, and a short per-target code (a hash) that lets other users see when two reports
about the same player come from the same account.
No real names, e-mails or Battle.net information. Reports you remove in the first hour are withdrawn from other
users; reports older than that stay on the computers that received them.

**Commands:** `/karma` (window), `/karma quick`, `/karma options`, `/karma report`. The minimap button opens the window
(right-click: options, Shift-click: links and reports).

**Free and open source** (GPL-3.0): <https://github.com/Aphrodite2430/KarmaOfWarcraft>

**Reporting problems and ideas.** Join the Discord: <https://discord.gg/7tfKq2wEM8>. In game, `/karma report` opens a
window with the addresses and the debug report: press *Copy*, then Ctrl+C, and paste it in your post. The debug report
has no character names and no notes. Bugs can also go to the
[GitHub issues](https://github.com/Aphrodite2430/KarmaOfWarcraft/issues) or the comments here.

*World of Warcraft is a trademark of Blizzard Entertainment, Inc. This project is not affiliated with or endorsed by
Blizzard Entertainment.*

---

**File release notes (first upload):**
Closed beta 1. Window, tooltip, Group Finder, quick rating and sharing between users. Not yet tested with many players.
