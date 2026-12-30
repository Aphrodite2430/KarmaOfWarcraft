# Community blacklist

**Branch `claude/community-blacklist`. It stays separate from `main` until the developer says otherwise: do not open a
pull request from it.** (Merging a pull request that changes the version in the `.toc` publishes a release.)

## Format (decided)
One name per line: `Name Surname`. Nothing else is needed from the list: the identifier (GUID) of a character is already
kept by the addon on the computer of the player (`Guids.lua`), so a listed character that changes name is still recognized
when the addon has seen both names. Blank lines, lines without a surname and lines with `;` or `|` are skipped.
The community's own list also carries a GUID and a Discord message id for some names; we do not use them.

## Where it is shown (0.40.0)
Red line "On the community blacklist" (or "..., as <old name>") in the tooltip and in the player window, only when the switch is on.
Not in a karma, not sent, not in the guild window.

## Step 1 (0.40.0)
- Options, category *Community blacklist*: a switch (off by default) and an area where the player pastes the text of a list.
- The text is stored in the saved variables (`db.blacklist = { enabled, text }`), on this computer only. Up to 600000 characters.
- It is read as described above. It is never sent (the sync does not know it; a test checks
  it) and *Delete my data* removes it.

## Decided
- The addon contains no list. The list is published by the community on its own Discord and pasted by the player.
- CurseForge policy: no pre-populated lists of named players in the package. A framework in which the player brings the text is the
  proposed compromise. Ask CurseForge support to confirm before a release.

## To decide next
How a listed player asks for a review, what the list may say about the reason, an alert when a listed player joins the group, how the list is kept up to date.
