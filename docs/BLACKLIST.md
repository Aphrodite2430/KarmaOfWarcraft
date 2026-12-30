# Blacklist

**Branch `claude/community-blacklist`. It stays separate from `main` until the developer says otherwise: do not open a
pull request from it.** (Merging a pull request that changes the version in the `.toc` publishes a release.)

## What it is
A list of people the player does not want to play with, written by him in the options (*Blacklist*): one name per line,
`Name Surname`. Blank lines, lines without a surname and lines with `;` or `|` are skipped. The text is kept in the saved
variables, on this computer only, up to 600000 characters. Nothing else is needed from a list that comes from elsewhere: the
identifier (GUID) of a character is already kept by the addon (`Guids.lua`), so a listed character that changes name is still
recognized when the addon has seen both names.

## What a listed player gets
- A report of **-750** (private constant `Blacklist.WEIGHT`), reason "Blacklist", reviewer "Blacklist#<line>" where the line is the
  line of the text. It is the first of the history, it does not decay, it is **not stored** (it is added when the reports are
  computed, `Entries` in `Core.lua`) and so it is never sent: when the name leaves the text, the report is gone. Karma 250
  (a floor of 0).
- The tooltip and the Group Finder show "Blacklist" instead of the karma; a group with a listed member shows "Avg Blacklist".
- A warning when a listed player is in the group (once until you leave the group), even with the karma warnings turned off.
- The player window shows the report in the history, and a red line.

## Where the list comes from
The addon contains no list. A community publishes its own (for example on Discord) and the player pastes it. The options page
says it: "for a list of players known for bad behaviour visit Discord", the word opens the links page.
CurseForge policy: no pre-populated lists of named players in the package; a framework where the player brings the text is the
proposed compromise. Ask CurseForge support to confirm before a release.

## Not decided
How a listed player asks for a review, an expiry for old lists, how the list is kept up to date.
