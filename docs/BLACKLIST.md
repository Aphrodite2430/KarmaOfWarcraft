# Blacklist

Released as 0.40.0 (beta). The branch was kept apart until the developer said it could go.

## What it is
A list of people the player does not want to play with, written by him in the options (*Blacklist*): one name per line,
`Name Surname`. Blank lines, lines without a surname and lines with `;` or `|` are skipped. The text is kept in the saved
variables, on this computer only, up to 600000 characters. Nothing else is needed from a list that comes from elsewhere: the
identifier (GUID) of a character is already kept by the addon (`Guids.lua`), so a listed character that changes name is still
recognized when the addon has seen both names.

## The text
One text (`db.blacklist.text`), written by the player or pasted from a list published elsewhere. Comment lines (`#`) are skipped; a
comment with a date `YYYY-MM-DD` (for example `# Last update: 2026-12-31`) is shown as the date of the last update. A list
pasted again does not replace the names of the old one by itself: the player removes the old lines first. (A test version had two
areas, one for the player and one for a community: it was dropped as too separated; a second text found in the saved data is
joined to the first.) The menu of a player (right click) has *Add to blacklist* and *Remove from blacklist*.

## What a listed player gets
- The word **Blacklist** (red) instead of the karma, everywhere: tooltip, player window, recent players (a group with a listed
  member shows "Group average: Blacklist"), search, Group Finder ("Avg Blacklist"), `/karma info`.
- The karma and the reports are **not changed**: no report is made, nothing is stored about the player, nothing is sent.
  Everything is computed on the player's computer from the text of the list.
- A warning when a listed player is in the group (once until you leave the group), even with the karma warnings turned off:
  a chat line, a sound and a big red message in the middle of the screen with the names (7 seconds, a click closes it).
- A listed character that was renamed is recognized through the identifier that `Guids.lua` keeps: "Blacklist, as <name>".

## Guilds (0.41.0)
A guild is written between braces, one per line: `{Guild Name}`, with the source after it like for a player
(`{Guild Name}-Discord Community Server`). The name is matched without regard to case and extra spaces (`Blacklist.GuildListed`,
`GuildSource`, `HasEntry`); the key kept in the set is `{lowercase name}`, which cannot clash with a player (no braces in a name).
`Normalize`, `Clean`, the offers (`{Guild}` or `{Guild}=Origin`) and `AddMany` treat the lines like the players. They are never
put on the ignore list of the game and are skipped by `Remove`. **Warning:** when a member of a listed guild is in the group
(and is not listed himself), chat line "Blacklist warning: <name> is a member of a blacklisted guild." and the big message
("Member of a blacklisted guild: ..."). The guild of a player is known only when he is close to us (`ns.UnitGuild`), so the check
runs again as soon as `Played.lua` learns it (`ns.GroupGuildSeen`), not only when the player joined; once per stay in the group.
The page of a player and the page of a guild have a button *Add to blacklist* / *Remove from blacklist* (not on your own
page); a listed guild shows the word Blacklist instead of the guild karma, as a player does. The tooltip of a unit shows
`Karma: Blacklist (source)` and, for a listed guild, `Guild karma: Blacklist (source)`. **Not shown yet:** nothing in Group
Finder for a guild (the guild is not available there): open item until a workaround is found. The right-click menu of a player has *Add guild to blacklist* / *Remove guild from blacklist* when his guild is known.

## The ignore list of the game (option, off by default)
`Blacklist.SyncIgnore()` brings the ignore list of the game in line with the text: it adds the listed names and takes off the ones
that left. The names that it added are kept in `db.blacklist.ignored`, and only those are ever taken off (turning the option off,
*Delete my data*, a name removed from the text). A name that the player already ignored by hand is not taken over. It works
5 names at a time, 0.6 s apart; with 50 names on the ignore list (private constant `MAX_IGNORE`) the rest is skipped and
counted. It runs after Save, Empty, the menu of a player, the option, and 6 seconds after login. The debug report has the counts.
Not verified in game: how Forever treats a name without server in the ignore list.

## The source of a name (0.41.0)
A line is `Name Surname-Source` (the name never contains a hyphen; the source is what follows the first one). Sources:
the player who shared the name (`BlacklistShare`), the player himself (menu of a player, or a new line saved by hand
without one), and `Discord Community Server` (`Blacklist.DISCORD`, the public list: anybody can check it on Discord). `Normalize`
runs when the text is saved from the options: a line that was already in the saved text is left as it is; a new line gets the
player's own name when it has no source, keeps its source when it is the player's own (or one of his characters) or Discord
Community Server, and gets the player's own name instead of any other source, and a window (`ExplainChanged`) says why. What
travels in an offer is the name and, when it has a source that is not the sender himself, its origin (`Name Surname=Origin`, `D` for
Discord Community Server): the receiver writes `Name Surname-Sender, via Origin`, so the sender is always the one who vouches
and the origin is only what he says; an origin that does not look like a character name is dropped; names with a hyphen are refused.
Limits: nothing is tamper-proof on the player's computer, and the addon cannot check that a line labelled
`Discord Community Server` really is on that list: whoever reads a name can check it on Discord. A list in this format needs
0.41.0 or newer: an older version would read the hyphen as part of the name.

## Offering the list (0.41.0)
Buttons in the page (Group, Raid, Guild, Player + a name) and an entry in the menu of a player. `BlacklistShare.lua`, own
addon prefix `KoWB`; messages `2;H;<id>;<names>;<chunks>` and `2;D;<id>;<n>;<entry>;...` (see `docs/PROTOCOL.md`). Never
automatic: the sender presses a button, the receiver sees a window and accepts or declines. Accepted names are added to the
end of the receiver's text, as `Name Surname-<sender>`. Receiving can be turned off (`db.blacklist.receive = false`).
Dropped without a window: messages from oneself, from somebody on the own list or ignored in the game, with a wrong version,
id, size, prefix or channel, offers with nothing new, a fourth offer while three wait, and any offer from a player whose offer
was declined in the last 10 minutes. Limits: 300 names, 60 messages sent (80 received), 5 offers being received, 90 s to receive one.
Not verified in game: whispers to a name without a server, and the group channels of Forever.

## Where the list comes from
The addon contains no list. A community publishes its own (for example on Discord) and the player pastes it. The options page
says it: "for a list of players known for bad behaviour visit Discord", the word opens the links page.
CurseForge policy: no pre-populated lists of named players in the package; a framework where the player brings the text is the
proposed compromise. Ask CurseForge support to confirm before a release.

## Review (decided)
The addon does not decide who is on a list and has no review of its own: the lists are the player's own. For the list of the
community that this was made for, a listed player who wants his position reviewed goes through our Discord, which sends him to
the Discord of the community, where he opens a ticket to discuss it. The community keeps the list and decides.

## Not decided
An expiry for old lists, how a list is kept up to date (today the player pastes it again).
