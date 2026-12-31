<p align="center"><img src="branding/KarmaOfWarcraft_logo_512.png" alt="Karma of Warcraft" width="160"></p>

# Karma of Warcraft

A player reputation addon for **World of Warcraft: Forever**. Leave a positive or negative report about a character, see their karma in the tooltip, and get a warning when you group up with someone with a bad record.

> **Status: early development.** Reports are shared with other users of the addon through a hidden chat channel (experimental, see [How sharing works](#how-sharing-works)). The addon has been written for the Forever client (`Interface: 16001`) and has had little real-world testing.

> **Closed beta.** The addon is in early development: expect changes, bugs and data that may be reset between versions.
> Nothing has been tested with many players yet. Please report problems (see [Reporting problems](#reporting-problems)).

## Features

- **Karma score.** Every player starts at **1000**. Each report adds or removes points depending on its category. Reports about the same event count once: reports of the same kind within 24 hours are one episode, each witness adds a quarter, up to twice the weight (a raid that saw a ninja loot costs the player 150 points, not 675). Episodes on different days add up in full, so repeating a behaviour keeps costing points.
- **Report window.** Player summary (name, class, guild, karma), report history and a panel to leave a new report. Open it from the right-click menu on a player's portrait, with `/karma rate`, or from the minimap button (left-click: your own karma, right-click: options).
- **Search.** Look up any player that has at least one report. Unknown players show "Not found" with a hint on how the search works.
- **Tooltip and group warning.** The tooltip shows a player's karma; you get an alert when someone at or below the warning threshold joins your group.
- **Anti-spam.** One new report per player per hour. During that hour you can only edit or remove the report you just made.
- **Reviewer level.** Only characters of level 15 or higher (when the first dungeons open) can leave reports, and only about players within 10 levels of their own, measured when they met (group or trade). A fresh alt can no longer rate max-level players. A player whose level is not known can't be rated.
- **Sharing.** Reports, including a note (up to 190 characters), are exchanged with other users through a hidden channel. Only reports written by the sender are accepted. The first time you start the addon it asks for your consent: until you answer nothing is sent or received. You can change your mind with `/karma sync on|off` or in the options.
- **Note filter.** Offensive words in notes (English, Italian, French and German) are shown as asterisks, both on the sender's side and when displaying received notes. Lists are in `Censor.lua`.
- **Guild karma.** Guilds have their own karma (start 1000, own categories, same rules as players). Open a guild from the guild line of a player, with `/karma guild [name]` or with the search bar.
- **Two karma values.** Every player and guild shows a total karma and a second one without the reports written by members of the same guild (for a guild, its own members), so large guilds can't silently inflate a score.
- **Same-guild transparency.** Reports written by a member of the reported player's guild are flagged, so large guilds can't silently inflate someone's karma. The flag does not change the score. A guild cannot raise its own karma: the positive reports of its members are listed (marked *Member, not counted*) but do not count. Their negative reports do, because a member is often the best witness of a bad guild.
- **Word scale (experimental, off by default).** Option *Words instead of numbers for karma* (or `/karma words on`): the number gets a word next to it - Exemplary (1100+), Trusted (1040+), Good (1020+), Average (980-1019), Doubtful (950+), Risky (880+), Avoid (below), or Unknown when nobody reported the player. The score itself does not change. The bands are a first proposal.
- **Recent players by activity.** The *Recent* tab can show the players divided by activity (dungeon, raid, battleground, group in the open world), newest first, with the trades in a section of their own and the rest under *Other players*. Each section can be collapsed or closed; a player who was in several activities appears in each, but is rated once (the other places show what you gave). A switch (*By run* / *By player*) goes back to the flat list. The activities are kept locally for 14 days and never shared; see `docs/DESIGN-RUNS.md`.
- **New version notice.** The addon cannot look at CurseForge, so the users tell each other: every client announces its version on the sync channel (a message with only the version number), and when two different users report a newer one the chat says so once. It is shown again at the next login until you update. Nothing is downloaded.
- **Reviewers are pseudonyms.** Reports show who wrote them only as a pseudonym, a creature and four digits (`Murloc#0014`), followed by the reviewer's karma rounded to the hundred (`~1200`). The pseudonym exists only on your computer and cannot be turned into a name. On the page of any player a line says what they tend to write in the reports they leave (*Positive* or *Negative*, with the numbers, a tie counts as positive). The **Ignore** button on a report hides that reviewer and leaves their reports out of the scores you see; the *Ignored reviewers* options page lists them (by pseudonym) and undoes it. See `docs/DESIGN-REVIEWERS.md`.
- **My group.** A tab in *Recent players* (or `/karma group`) lists the other members of your group or raid with their karma, lowest first, and the group average.
- **Window.** Drag it to move it; drag the corner grip (or use the options, or `/karma window scale`) to make the whole window bigger or smaller (70%-140%). Position and size are remembered.
- **Quick rating.** After an activity (or from *Recent players*, or with `/karma quick`) you can go through the players you have not rated yet, one at a time: pick a category, write an optional note, *Submit and next*.
- **Reliable at a glance.** A score based on fewer than 3 reports is drawn in paler colours and marked *low confidence*. A small tick (above 1000) or cross (below 1000) sits next to scores, so good and bad do not depend on colour alone (can be switched off in the options).
- **Guidance.** A short welcome guide on first start (the `?` button shows it again), helpful empty states, tooltips on every control and on each category (with its weight and how reports age), a character counter on notes and a confirmation after each report.
- **Themes.** `modern-gold` (default), `modern-dark` and `forever` (native Warcraft look), plus eight festival themes: `christmas`, `darkmoon`, `lunar`, `love`, `noblegarden`, `midsummer`, `harvest` and `hallow`. They are chosen by hand, or with the option *Change theme with the in-game festivals* (off by default) the window wears the theme of the festival that the game calendar lists for today.
- **Localization.** English by default, with Italian, French, German and Russian (the French, German and Russian texts are machine-assisted first drafts: corrections are welcome). Easy to extend.

### Karma scale

| Category | Effect |
|---|---|
| Reliable | +15 |
| Helpful | +10 |
| Skilled player | +10 |
| AFK / inactive | -15 |
| Ignores mechanics | -20 |
| Leaves the group | -25 |
| Toxic / abusive | -40 |
| Ninja looting | -75 |
| Scam | -100 |

Negative weights are larger than positive ones on purpose: trust is slower to earn than to lose. Scores are computed from the categories, not stored, so the scale can change without migrating data. The scale lives at the top of `Core.lua`.

## Installation

**From CurseForge:** install it with the CurseForge app, with the game set to *WoW: Forever*. While the addon is in beta, the app only offers beta files if you choose to receive them.

**By hand:** download the zip of a release from the *Releases* page (or `python3 tools/build_zip.py` in a checkout), unpack it so that the folder is named **`KarmaOfWarcraft`** and put it in the `Interface/AddOns` folder of the Forever client, then restart the game. A plain copy of the repository does not have the libraries (see below) but works.

**Libraries.** Packaged releases include LibStub, CallbackHandler, LibDataBroker and LibDBIcon (fetched by the CurseForge packager, see `.pkgmeta`). In a plain git checkout `Libs/` does not exist and the line that loads `embeds.xml` is commented out in the `.toc` (otherwise the game reports missing files): the addon still works, using the libraries of other installed addons if present, or its own minimap button. When the packager builds a release it adds the libraries and switches that line on (see the markers in the `.toc` and `docs/RELEASING.md`).

If the client reports the addon as out of date, enable "Load out of date AddOns" or check the number with `/dump (select(4, GetBuildInfo()))`.

## Commands

`/karma` or `/kow`

| Command | What it does |
|---|---|
| *(no argument)* | Open / close your karma window |
| `rate [name]` | Open the window for a player (your target if no name) |
| `search <name>` | Look up a player (`Name Surname`) or a guild |
| `info [name]` | Print a player's karma in chat |
| `data [delete]` | Show what is stored; `data delete` asks, then deletes all your data (reports are withdrawn from the other users) |
| `guild [name]` | Open a guild (your target's guild, or yours if no name) |
| `remove [name]` | Remove your report |
| `list` | List your reports |
| `warnings on\|off` | Group warnings |
| `threshold N` | Warn at or below this karma (default 960) |
| `language [auto\|code]` | Change the addon language (default: the client's) |
| `report` | Links to report a problem (Discord, GitHub, CurseForge) and the debug report to copy (no character names, no notes) |
| `report` | How to report a problem (address of the CurseForge comments) |
| `recent` | Players you played with recently |
| `quick` | Rate the players you played with, one after the other |
| `remind [on\|off]` | Reminder to rate the players you played with |
| `options` | Open the options (inside the karma window) |
| `minimap` | Show / hide the minimap icon |
| `lfg [on\|off\|status]` | Karma in the Group Finder (experimental) |
| `words [on\|off]` | Karma as words (experimental) |
| `group` | Karma of the players in your group (the *My group* tab) |
| `window [reset\|scale <0.7-1.4>]` | Reset the window position and size, or set its scale |
| `debug consent [reset]` | Test only: show the consent window again (reset = also forget the answer) |
| `sync [on\|off\|now]` | Show sharing status or turn sharing on / off |
| `notes on\|off` | Show or hide notes written by other users |
| `theme [name]` | Show or change the window theme |
| `help` | Show the command list |

## Tests

`tests/harness.lua` runs the addon against stand-ins for the game (about 700 checks; `cd tests && texlua harness.lua`, and `RESTORED=1 texlua harness.lua` for the other login case), `tests/syntax.lua` checks that every file parses, `tests/perf_raid.lua` measures a raid of 40 (see `docs/PERFORMANCE.md`). The package for the game leaves the `tests` folder out.

## Project layout

| File | Purpose |
|---|---|
| `Core.lua` | Data, karma scale, anti-spam rules, module lifecycle |
| `Theme.lua` | Themes and widget "skins" |
| `Dialog.lua` | The karma window |
| `Tooltip.lua` | Tooltip line and right-click menu entry |
| `Update.lua` | the "newer version available" notice |
| `Alias.lua` | pseudonyms of reviewers, their tendency, the ignored reviewers |
| `Scroll.lua` | the scrolling area used by the options, the recent players and the search |
| `BlacklistShare.lua` | offering the blacklist to other players, and receiving offers |
| `Blacklist.lua` | the player's own blacklist (branch only) |
| `Guids.lua` | recognises a renamed character from the game's own identifier (local only) |
| `DebugAsk.lua` | the beta window that asks to send the debug report |
| `Data.lua` | format number of the saved data, the steps that update it, `/karma data` and the deletion |
| `Debug.lua` | the *Links and reports* page of the options and the debug report |
| `Notice.lua` | Early development notice |
| `Played.lua` | Tracks who you played with and shows the reminder |
| `RecentView.lua` | Recent players view |
| `QuickView.lua` | Quick rating, one player at a time |
| `Group.lua` | Low-karma group warning |
| `OptionsView.lua` | Options view inside the window (theme previews, toggles) |
| `Options.lua` | Entry in the game's options menu (opens the view) |
| `Lfg.lua` | Karma in the Group Finder (experimental) |
| `Sync.lua` | Sharing through the hidden channel |
| `Censor.lua` | Offensive-word filter for notes |
| `Hash.lua` | SHA-256 (plain arithmetic) for the per-target account token |
| `Minimap.lua` | Minimap button (LibDBIcon, with a built-in fallback) |
| `embeds.xml` | Loads the libraries the packager adds in `Libs/` |
| `Commands.lua` | Slash commands |
| `Locales/` | Translations |
| `Media/` | Textures (TGA) |
| `branding/` | Logos for the project page (not packaged) |
| `docs/` | Releasing guide and project page text (not packaged) |
| `tools/` | Translation check and zip builder (not packaged) |
| `.github/` | Checks and release workflows, issue templates |
| `.pkgmeta` | Packager settings: libraries to pull in, files to leave out |

Saved data layout (account-wide `KarmaOfWarcraftDB`):
`votes[target][reviewer] = { cat, note, t, lvl }`, designed so that reports from other users can be added later.

## Identity on Forever

Forever has no realms: every character belongs to one ruleset (Normal, PvP, Roleplay, Roleplay PvP, Hardcore) and rulesets are completely separate worlds. Character full names are unique across all rulesets, so a player is identified by their full name, name and surname (for example `Aforean Ambisart`). Keys are stored as `Name-Surname`. Guild names are only unique inside a ruleset, so a guild is identified as `Guild Name#ruleset`; the addon reads the ruleset of your character with `C_GameRules.IsGameRuleActive`. `/karma sync` prints the ruleset it detected.

## How sharing works

The addon joins a hidden chat channel (`KoWSync`) a few seconds after login, as a temporary channel so that it takes the last free number and the game's own channels keep theirs (it does not show in your chat windows, but appears in the channel list), and exchanges small addon messages (protocol v3, see the header of `Sync.lua`):

- **Report (`R`)**: sent when you create or edit a report, after connecting (your newest reports), and as a reply to a query.
- **Remove (`D`)**: sent when you remove a report.
- **Query (`Q`)**: sent when you hover a player, open their window or group with them; whoever wrote a report about that player answers.

**Trust model.** The reviewer is never part of the message: it is the sender, whose name the game stamps on every addon message. So a report can only come from its author, and nobody can speak for someone else. Receivers reject reports from reviewers below the minimum level, more than one new report per reviewer and player per hour, edits outside that hour, timestamps too far in the future, and senders that flood or exceed their storage quota.

**Guilds.** Guild reports use their own message kinds (`GR`, `GD`, `GQ`) and identify the guild as `Guild Name#ruleset`. Receivers only accept guilds of their own ruleset, and check that a report's category belongs to the right kind (a player category can't be used on a guild and vice versa). Whether a report comes from a member is decided by comparing the reviewer's guild hash with the hash of the guild's name and ruleset.

**Notes.** A report can carry a note of up to 190 characters: the report message carries the first 50, and when the note is longer a second message follows with the whole text (older versions ignore it and keep the first 50). Both the sender and the receiver strip control characters, separators and chat escape sequences and cut the text to the limit, so a note is plain text only. Notes written by other users can be hidden with `/karma notes off`.

**Same guild.** Each report carries a short hash of the reviewer's guild name and of the guild they saw the player in (the names themselves are never sent). When a report's reviewer guild matches the player's guild, it is marked "Same guild". The receiver trusts its own knowledge of the player's guild over the reviewer's claim.

Messages are rate-limited (one per second) and queries are cached to keep traffic low.

### Who can be rated, and how reports age

- You can start a report about a player only after being in a group with them within the last 14 days, and only if you spent at least 30 seconds together (so a layer swap or a quick invite does not count) or completed a trade with them. The reminder after you leave a group only offers players you spent at least 5 minutes with; others are still listed under *Recent players*. A player you already rated is offered again (reminder and *Recent players*, marked "rated N d ago") when you play with them again and your rating is at least 7 days old for guildmates, 1 day for everybody else; rating again replaces the old report.
  Guilds: you belong to it, or you played with one of its members.
- A report counts fully for 3 months, at half value from 3 to 6 months, a quarter from 6 to 12 months, and not at all after 12 months.

Both rules are enforced by each client for its own reports and applied to what it receives where possible. Other users can't prove that you played with someone, so this raises the cost of fake reports without making them impossible.

### Alts and accounts

The game doesn't tell addons which characters belong to the same account, so Karma of Warcraft works around it:

- Characters you log in with are remembered locally. They can't rate each other, and once one of them has
  reported a player or guild, your other characters can't report the same target.
- Each shared report includes a short per-target token (`SHA-256(secret|target)`, first 8 hex characters).
  Other users keep one report per token and target. The secret never leaves your machine, and tokens of different
  targets can't be linked together.

This raises the cost of vote stuffing but is not tamper-proof: modified clients can forge or drop the token,
and other people's alts can't be discovered.

## Privacy and what is shared

The full notice is in [`docs/PRIVACY.md`](docs/PRIVACY.md) and the common questions are in [`docs/FAQ.md`](docs/FAQ.md). In short:

Sharing starts only after you accept the consent window shown at the first start (closing it without choosing means no). It can be turned off in the options or with `/karma sync off`. When it is on, each report you write is sent to other
users of the addon through the hidden channel `KoWSync`. A message contains:

- your character's name (the game adds it to every addon message; it is how receivers know who wrote the report);
- the name of the rated character, or the guild name for guild reports;
- the category, the time of the report, your level at the time;
- short hashes of your guild and of the rated player's guild, not the names;
- your note (at most 190 characters, filtered);
- once at the login and every two hours, a short message with the version of the addon (`0.35.0`);
- a short per-target code: the first 8 characters of `SHA-256(your account secret | target)`. Receivers keep one report per
  code and target. The secret never leaves your computer and codes of different targets cannot be linked.

The addon also sends short *requests* ("who has reports about this name?") when you hover a player, join a group or open a window, so other users can see which names you looked at. Not sent: real name, e-mail, Battle.net information, anything about your other characters. Reports are kept in
`SavedVariables` on your computer (and on the computers of the users who received them) until they are older than the
decay period (a year plus a month).

You can remove a report during the hour after you wrote it: the removal is sent as well. **Delete my data** (options, General, or
`/karma data delete`, after a confirmation) withdraws all your reports the same way and clears everything the addon stored on your
computer (reports, players played with, activities, trades, the secret above); your settings stay. `/karma data` shows what is
stored. A withdrawal is received only by the users who are online when it is sent: the others keep their copy until it expires.
Questions or removal requests: open an issue.

## Blizzard's add-on policy

The addon is free, the code is open (GPL-3.0), it shows no advertisements or donation requests, and it uses chat
sparingly: one message per second at most, query and reply cooldowns, and per-sender limits on what it accepts. Blizzard
can disable any add-on functionality at its discretion.

## Reporting problems

Open the options, category **Links and reports** (or `/karma report`): the page has the addresses (each has a **Copy** button: press it, then Ctrl+C), the debug report, and a button to reload the interface. **[Discord](https://discord.gg/7tfKq2wEM8)** is the best place for reports, suggestions and translations; **GitHub issues** (a form asks for what is needed) is for bugs; the **CurseForge** page has the comments. Add the debug report to your message (Shift-click on the minimap button opens the same page). It contains no character names (the *Identity* line has only the shape of the names: length, space, hyphen) and no notes, so there is nothing to hide before you paste it. If you use an error-catching addon, add the errors that mention KarmaOfWarcraft.

## Translating

English text is the key. Copy `Locales/itIT.lua` to a new file named after the locale (for example `deDE.lua`), change the locale code at the top (`ns.Locales.deDE`), translate the values on the right keeping `%s` / `%d` in place, add the file to `KarmaOfWarcraft.toc` after `Locales.lua` and add one line to `ns.LANGUAGES` in `Locales/Locales.lua`. Missing strings fall back to English. Players can pick the language in the options (default: the client's language).

## Roadmap

- Verify more of what other users claim (for example the reviewer's level), shard the channel if it fills up, and consider an optional server.
- Karma in more places (friends list, guild roster).
- Group Finder: confirm on the real client how applicants are shown.
- More translations.

## Known limitations

- The addon is open source and runs on the player's computer, so a modified client can send false data (for example a made-up reviewer or target level, or clock). Receivers apply the rules to what they get, but cannot verify everything.
- Reports are only available while their author is online (or after you have received them once): the network is not a central database.
- A renamed or transferred character starts again from zero: reports are tied to the character's name and surname, not to an internal identifier. This is deferred on purpose.
- The Group Finder integration is experimental: it has been seen working on the group list only, and leaders whose name the client hides show no karma.
- Nothing has been tested with many real players yet, and the exchange between two clients has not been confirmed in practice.
- Custom chat channels have a player cap and addon messages may be restricted in some situations (for example inside instances); behaviour on Forever still has to be confirmed in practice.
- Class, level and guild are only known for players you have had a unit for (target, group, menu). The same-guild flag needs the guild to be known by the reviewer or by you; otherwise a report is simply not flagged.
- Notes are free text visible to other users. They are short, sanitized and run through a word filter, but a filter is never complete (it won't catch spaced-out letters or new slang, and it only knows English, Italian, French and German, not Russian). Hide notes with `/karma notes off`.

## License

Karma of Warcraft is free software, released under the **GNU General Public License v3.0**. See [`LICENSE`](LICENSE) for the full text.

World of Warcraft is a trademark of Blizzard Entertainment, Inc. This project is not affiliated with or endorsed by Blizzard Entertainment.
