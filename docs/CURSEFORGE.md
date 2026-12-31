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

# Karma of Warcraft

A player and guild reputation addon for **World of Warcraft: Forever**. Leave a positive or negative report about a character or a guild, see their karma in the tooltip, and get a warning when you group up with someone with a bad record.

> **Closed beta.** Things will change, break and be removed. Please report problems and ideas on Discord: https://discord.gg/7tfKq2wEM8

## Features

- **Karma score.** Every player and guild starts at 1000. Each report adds or removes points depending on its category. Reports about the same event count once: reports of the same kind within 24 hours are one episode, each witness adds a quarter, up to twice the weight (a raid that saw a ninja loot costs the player 200 points, not 900). Episodes on different days add up in full, so repeating a behaviour keeps costing points.
- **Report window.** Player summary (name, class, guild, karma), report history and a panel to leave a new report. Open it from the right-click menu on a player's portrait, with `/karma rate`, or from the minimap button (left-click: your own karma, right-click: options).
- **Search.** Look up any player or guild that has at least one report. Unknown names show "Not found" with a hint on how the search works.
- **Tooltip and group warning.** The tooltip shows a player's karma (and, if you like, a word of the scale such as *Trusted* or *Risky*); you get an alert when someone at or below the warning threshold joins your group. Karma also shows in the Group Finder (experimental).
- **Anti-spam.** One new report per player per hour. During that hour you can only edit or remove the report you just made.
- **Reviewer rules.** Only characters of level 15 or higher can leave reports, and only about players within 10 levels of their own, measured when they met (group or trade). A fresh alt can't rate max-level players.
- **Sharing.** Reports, including a note (up to 190 characters, sent as a second message when it is longer than 50), are exchanged with other users through a hidden channel. Only reports written by the sender are accepted. The addon asks for your consent at the first start: until you answer, nothing is sent or received. Change your mind in the options or with `/karma sync on|off`.
- **Note filter.** Offensive words in notes (English, Italian, French and German) are shown as asterisks, both on the sender's side and when displaying received notes.
- **Guild karma.** Guilds have their own karma, with their own categories and the same rules as players. Open a guild from the guild line of a player, with `/karma guild [name]` or with the search bar.
- **Two karma values.** Every player and guild shows a total karma and a second one without the reports written by members of the same guild (for a guild, its own members), so large guilds can't silently inflate a score. Reports written by a member of the reported player's guild are flagged as well. A guild cannot raise its own karma: the positive reports of its members are listed (marked *Member, not counted*) but do not count. Their negative reports do, because a member is often the best witness of a bad guild.
- **Reports fade with time.** Full weight for 3 months, half until 6, a quarter until a year, then nothing.
- **Recent players by activity.** The list of recent players is divided by what you did together (dungeon, raid, battleground, arena, open world), so you rate the right people; a group tab shows the average karma of your current group.
- **Blacklist.** Your own list of the players you do not want to play with: one name per line in the options. A listed player is shown as **Blacklist** instead of the karma everywhere (tooltip, player window, recent players, search, Group Finder), you get a big warning when one of them is in your group, and an option puts them on the game's ignore list too (only the names the addon added are ever taken off). Add or remove a player from the right-click menu. A guild goes in the list between braces, `{Guild Name}`: you are warned when one of its members is in your group. Every name keeps its source (you, the player who shared it, or the public list of the community on Discord). The list stays on your computer: nothing is sent unless you press *Offer*, and the other player gets a window and accepts or declines. Karma and reports are not changed by it.
- **Quick rating.** After an activity (or from Recent players, or with `/karma quick`) you can go through the players you have not rated yet, one at a time: pick a category, write an optional note, Submit and next.
- **Reliable at a glance.** A score based on fewer than 3 reports is drawn in paler colours and marked *low confidence*. A small tick (above 1000) or cross (below 1000) sits next to scores, so good and bad do not depend on colour alone (can be switched off in the options).
- **Guidance.** A short welcome guide on first start (the `?` button shows it again), helpful empty states, tooltips on every control and on each category (with its weight and how reports age), a character counter on notes and a confirmation after each report.
- **Themes.** Three everyday styles (`modern-gold` by default, `modern-dark` and `forever`, the native Warcraft look) and eight festive ones: Lunar Festival, Love is in the Air, Noblegarden, Midsummer, Harvest Festival, Hallow's End, Winter Veil and Darkmoon Faire. An option (off by default) switches to the festive theme while the in-game festival is on; your chosen theme is never overwritten.
- **Languages.** English, Italian, French, German and Russian. The addon follows the game language, or pick one in the options.
- **Reviewers are pseudonyms** (`Murloc#0014`, with their karma rounded to the hundred). A player's page says if they tend to leave positive or negative reports; a report can be ignored with one button, without ever showing a name.
- **New version notice.** The chat tells you when other users of the addon run a newer version. Only the version number is exchanged.
- **Your data.** `/karma data` shows what is stored; *Delete my data* (options) or `/karma data delete` withdraws your reports from the other users and clears everything saved on your computer. Your settings stay.
- **Links and reports.** `/karma report` opens the options on the *Links and reports* page, with the Discord, GitHub and CurseForge addresses (a *Copy* button for each), a debug report to paste in your message and a button to reload the interface. The debug report has no character names and no notes.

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

### What is shared

For each report: your character's name (the game adds it to every message), the name of the rated character or guild, the category, the dates, your level, short hashes of your guild and of the rated player's guild (not the names), your note, and a short per-target code (a hash) that lets other users see when two reports about the same player come from the same account. No real names, e-mails or Battle.net information. Reports you remove in the first hour are withdrawn from other users; reports older than that stay on the computers that received them.

The blacklist is not part of this: it stays on your computer and leaves it only when you offer it to a player, your group, raid or guild; each of them chooses whether to accept.

### Commands

`/karma` (window), `/karma quick`, `/karma options`, `/karma report`. The minimap button opens the window (right-click: options, Shift-click: links and reports).

### Reporting problems and ideas

Join the Discord: https://discord.gg/7tfKq2wEM8. Bugs can also go to the GitHub issues (https://github.com/Aphrodite2430/KarmaOfWarcraft/issues) or the comments here.

Free and open source (GPL-3.0): https://github.com/Aphrodite2430/KarmaOfWarcraft

*World of Warcraft is a trademark of Blizzard Entertainment, Inc. This project is not affiliated with or endorsed by Blizzard Entertainment.*

---

**File release notes (first upload):**
Closed beta 1. Window, tooltip, Group Finder, quick rating and sharing between users. Not yet tested with many players.
