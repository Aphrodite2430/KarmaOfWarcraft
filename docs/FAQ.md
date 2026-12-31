# Frequently asked questions

## The basics
**What is it?** A reputation addon for WoW: Forever. You leave a positive or negative report about a player or a guild,
and everybody who has the addon sees their karma (start 1000) in the tooltip, in the Group Finder and in a window of its own.

**Who can I rate, and when?** Players you spent some time with in a group (or traded with) in the last 14 days. You need
level 15 or more and the other player must be within 10 levels of yours. One new report per player per hour.

**Why can't I rate a player I met a month ago?** The rule is meant to keep reports to people you really played with.
The addon forgets players after 14 days.

**Why do I see "Not found"?** Nobody has written a report about that name that you have received. Karma is built from
the reports of users who were online and shared; a quiet player has none.

**What is "low confidence"?** A score based on fewer than 3 reports. It is drawn paler, because one report can be wrong.

## Sharing and privacy
**What do I send to other people?** The reports you write (name of the rated player, category, date, your level, your
note, short hashes of the guilds) and the *requests* that ask other users for the reports of a name: when you hover a
player, join a group or open a window, the name is sent, so others can see which names you looked at. Not your real name,
your account or your other characters. Full list in `docs/PRIVACY.md`.

**Can others see who wrote a report?** In the window, no: you see a pseudonym like `Murloc#0014`, made on your own
computer. But the game attaches the character name to every addon message, so a person who reads the messages, or edits
the addon, can see it. The consent window says so.

**Is there a server?** No. The addon talks only to other players, through a hidden chat channel. It never connects
to the internet.

**I said no, and I want to change my mind.** Options, or `/karma sync on`. Until you accept, nothing is sent or received.

**How do I delete what I sent?** `/karma data delete` (or options, General, "Delete my data..."). It withdraws your
reports and clears what is stored. A computer that was offline keeps its copy until it expires (a year and a month).

**Somebody wrote something false about me.** You cannot delete a report about you. Ask the writer to withdraw it; if it is
abuse, tell us on Discord or in an issue. Reports lose weight after 3 months and disappear after a year.

**Why is there a "Closed beta" label?** The addon is being tested. Data of the 0.x versions will be cleared at 1.0.0
for a clean start; settings stay.

## Blacklist
**Can I blacklist a guild?** Yes: write its name between braces on a line of the list, as `{Guild Name}`. When a member of that guild is in your group you get the same warning as for a listed player ("<name> is a member of a blacklisted guild"), as soon as the addon can see his guild (it needs him to be close to you, so it can come a little after he joined). Nothing is shown about guilds in Group Finder yet.

**Can I share my blacklist?** Yes, in Options > Blacklist (or from the right-click menu of a player): you offer it to one player, your
group, your raid or your guild. Nothing is automatic: whoever receives it sees a window and chooses to accept or decline, and
only the names he does not have are added. You can turn the windows off with *Let others offer me their blacklist*.

## Karma
**How is karma computed?** 1000 plus the weight of each report, by category. Reports of the same kind within 24 hours
are one episode (each witness adds a quarter, up to twice the weight); different days add up. Reports lose weight after
3 months (half), 6 months (a quarter) and a year (nothing).

**Why two karma values?** The second one leaves out the reports written by members of the same guild, so a big guild
cannot raise its own score. A guild's positive reports about its own members do not count; negative ones do.

**Can I ignore someone who always leaves negative reports?** Yes. On a report press *Ignore* (twice): that pseudonym is
skipped everywhere, and you can undo it in the options, "Ignored reviewers". The page of every player shows how
positive or negative the writers of its reports usually are.

**Is it a score of how good a player is?** No. It is what other players reported about behaviour: ninja looting, leaving a
group, helping. Rate behaviour, not skill or opinions.

## Problems
**The window shows nothing / karma is missing.** Check that sharing is on (`/karma sync`). The addon only knows the reports
it received; at the first start it asks other users, which takes a few minutes.

**"Very high incoming traffic" appeared.** Many reports arrived in a minute (for example a whole raid logging in).
It is a notice, not an error. If it keeps appearing, tell us.

**An update notice appeared.** At least two other users announced a newer version. Update from CurseForge; old versions
work with the new one for two releases.

**Lua error.** Copy the report from options, "Links and reports" (button *Copy debug report*) and send it on Discord.
A beta may have errors; the more details the better.

**Renamed or transferred characters.** Reports follow the name of the character, so a renamed character starts again at 1000
and the old name keeps its reports. On your computer the addon recognises a renamed player by the game's own identifier:
the chat says so, the page shows *Formerly X*, and your play time is carried over so you can rate the person. If it is *your* character, the reports you wrote with
the old name stay yours (history, tooltip, counts), but cannot be edited or withdrawn with the new name. This is only
a note for you: nothing is sent and the shared reports are not moved.

**A window asks me to send the debug report.** It is a beta request, at most once every three days and never in a fight, a group or an
instance. It only opens the report; you decide whether to send it. *Don't ask again*, or the option in General, turns it off.

## Other
**Does it break Blizzard's rules?** It uses only the functions the game offers to addons, sends only chat messages between
players, and does not automate play. Blizzard can disable any feature. See `docs/RELEASING.md`.

**Which languages?** English, Italian, French, German, Russian. Only English is reviewed by the developer; the others are
unofficial translations and corrections are welcome.

**How can I help?** Test, report problems and ideas on Discord (https://discord.gg/7tfKq2wEM8), correct a translation,
tell your guild.
