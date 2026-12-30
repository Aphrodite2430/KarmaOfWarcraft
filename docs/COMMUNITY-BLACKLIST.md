# Community blacklist

**Branch `claude/community-blacklist`. It stays separate from `main` until the developer says otherwise: do not open a
pull request from it.** (Merging a pull request that changes the version in the `.toc` publishes a release.)

## Step 1 (0.40.0)
- Options, category *Community blacklist*: a switch (off by default) and an area where the player pastes the text of a list.
- The text is stored in the saved variables (`db.blacklist = { enabled, text }`), on this computer only. Up to 600000 characters.
- Nothing reads it yet: no syntax check, no tooltip, no window. It is never sent (the sync does not know it; a test checks
  it) and *Delete my data* removes it.

## Decided
- The addon contains no list. The list is published by the community on its own Discord and pasted by the player.
- CurseForge policy: no pre-populated lists of named players in the package. A framework in which the player brings the text is the
  proposed compromise. Ask CurseForge support to confirm before a release.

## To decide next
Format of the text, how it is shown, whether it counts in a karma (proposal: never), how a listed player asks for a review.
