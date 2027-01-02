# Text for the CurseForge project page

Copy these into the project's *Edit* page.

**Name:** Karma of Warcraft

**Summary** (short description, one line):
Know who you group with. Player and guild karma for WoW: Forever, from the reports of other players: in the tooltip, the Group Finder and a window of its own. Closed beta.

**Categories:** pick the ones closest to *chat and communication* and *group and social* in the list CurseForge shows.

**Game version of the files:** WoW: Forever.

**Logo:** `branding/KarmaOfWarcraft_logo_512.png`

**Description** (paste as it is; it uses Markdown):

---

# Karma of Warcraft

**Know who you are grouping with.** Every player and every guild in **World of Warcraft: Forever** gets a karma score built from the reports of the people who played with them. Rate the players you group with, and see the score of a stranger in the tooltip, in the Group Finder and in a window of its own: before you invite them, or after the run.

> **Closed beta.** Things will change, break and be removed. The karma becomes useful when other people use it too: if you group with another user, your reports start to mean something. Problems, ideas and test partners on Discord: https://discord.gg/7tfKq2wEM8

## How it works

1. **Play.** The addon remembers who you grouped or traded with (dungeon, raid, battleground, arena, open world).
2. **Rate.** Pick a category (*Reliable*, *Team player*, *Toxic*, *Ninja looting / scam*...) and, if you like, write a short note. Quick rating takes you through the players you have not rated yet, one at a time.
3. **Everyone sees the result.** Everybody starts at 1000. Good reports add points, bad ones take them away, and reports lose weight as they age.
4. **Decide.** The karma is in the tooltip, in the Group Finder, in the recent players list and in the window of the player. If someone with a bad record joins your group, you get a warning.

## What you get

- **Karma everywhere you look.** Tooltip (with an optional word of the scale, such as *Trusted* or *Risky*), player window with report history, recent players divided by what you did together, the average karma of your current group, and the Group Finder (experimental).
- **Guilds have karma too.** Own categories, own score, same rules. A guild cannot raise its own karma: the positive reports of its members are listed but do not count. Every score also comes without the reports of players from the same guild, so a big guild cannot silently inflate it.
- **Fair by design.**
  - Reports about the same event count once: reports of the same kind within 24 hours are one episode, each witness adds a quarter, up to twice the weight.
  - Reports fade: full weight for 3 months, half until 6, a quarter until a year, then nothing.
  - One new report per player per hour; only characters of level 15 or higher can report, only about players near their level, and only players you really played or traded with.
  - A score based on fewer than 3 reports is shown paler and marked *low confidence*.
- **Search.** Look up any player or guild that has at least one report.
- **Clear at a glance.** A tick above 1000, a cross below, so good and bad never depend on colour alone.
- **Look and language.** Three everyday themes and eight festive ones that follow the in-game festivals (optional). English, Italian, French, German and Russian.
- **Also included: your own blacklist.** A personal list of players (and guilds, written as `{Guild Name}`) you would rather avoid, with a warning when one of them is in your group. It stays on your computer: you can offer it to another player, who accepts or declines; nothing is automatic.

### Karma scale

| Player category | Effect |
|---|---|
| Reliable | +15 |
| Team player | +10 |
| Helpful | +10 |
| Skilled player | +10 |
| Ignores mechanics | -20 |
| AFK / leaves the group | -25 |
| Toxic / abusive | -40 |
| Ninja looting / scam | -100 |

| Guild category | Effect |
|---|---|
| Well organized | +15 |
| Friendly and welcoming | +10 |
| Fair loot rules | +10 |
| Helps new players | +10 |
| Constant drama | -15 |
| Toxic community | -40 |
| Abusive leadership | -40 |
| Scam / unfair loot rules | -100 |

Negative weights are larger than positive ones on purpose: trust is slower to earn than to lose.

### Privacy and control

- **Consent first.** At the first start the addon asks whether you want to exchange reports with other users. Until you answer, nothing is sent or received. Change your mind in the options or with `/karma sync on|off`.
- **What is shared:** for each report, your character's name (the game adds it to every message), the rated character or guild, the category, the dates, your level, short hashes of the two guilds (not their names), your note (up to 190 characters) and a short per-target code that lets other users see when two reports come from the same account. No real names, e-mails or Battle.net information. Reviewers are shown as pseudonyms (`Murloc#0014`).
- **Your data.** `/karma data` shows what is stored; *Delete my data* (options) or `/karma data delete` withdraws your reports from the other users and clears what is saved on your computer.
- **Notes are filtered:** offensive words (English, Italian, French, German) are shown as asterisks.

### Commands

`/karma` (window), `/karma quick`, `/karma options`, `/karma report`. The minimap button opens the window (right-click: options, Shift-click: links and reports).

### Reporting problems and ideas

Join the Discord: https://discord.gg/7tfKq2wEM8. Bugs can also go to the GitHub issues (https://github.com/Aphrodite2430/KarmaOfWarcraft/issues) or the comments here.

Free and open source (GPL-3.0): https://github.com/Aphrodite2430/KarmaOfWarcraft

*World of Warcraft is a trademark of Blizzard Entertainment, Inc. This project is not affiliated with or endorsed by Blizzard Entertainment.*

---

**File release notes (first upload):**
Closed beta 1. Window, tooltip, Group Finder, quick rating and sharing between users. Not yet tested with many players.
