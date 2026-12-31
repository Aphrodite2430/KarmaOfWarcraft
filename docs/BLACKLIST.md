# Blacklist

**Branch `claude/community-blacklist`. It stays separate from `main` until the developer says otherwise: do not open a
pull request from it.** (Merging a pull request that changes the version in the `.toc` publishes a release.)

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
