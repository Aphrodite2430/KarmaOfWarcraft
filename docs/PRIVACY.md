# Privacy notice

Karma of Warcraft is an addon for World of Warcraft: Forever. This page says what it stores, what it sends to other
players, who can see it, how long it lasts and how to remove it. It describes version 0.36 and is kept in step with the
code; the same text is summarised in the README. It is written by the developer, not by a lawyer.

## In short
- Nothing is sent until you accept the window shown at the first start. Closing it without choosing means no.
- There is **no server of ours**. The addon never connects to the internet. Reports travel between players in a hidden chat
  channel of the game, so they pass through the game's own servers, like any chat message.
- What you send is a report you wrote yourself, with your character name attached by the game. Every user of the addon can
  technically see which character sent it.
- You can withdraw your reports and delete everything the addon stored on your computer (`/karma data delete`).
- A copy of a report that is already on another player's computer can only be removed by that computer. The withdrawal
  reaches the users who are online when it is sent; the others keep their copy until it expires.

## What the addon stores on your computer
In the `SavedVariables` file of the addon (`KarmaOfWarcraft.lua`), for the whole account:

| Data | What it is | How long |
|---|---|---|
| Reports | The ones you wrote, and the ones you received from other users (rated name or guild, category, date, reviewer name, reviewer level, note, a short code per target) | A year, then one more month. |
| Played with | Players you shared a group with: name, seconds together, date | 14 days after the last contact (the window of the rule that lets you rate). |
| Activities and trades | Where and when you played with them: instance name, difficulty, times, members; one row per trading partner | 14 days; at most 60 activities and 100 trades. |
| Players seen | Class, level and guild of players you looked at or grouped with, so the tooltip can show them | Until nobody in your lists needs them. |
| Character identifiers | The game's own identifier of the players you met, with the name seen, so that a renamed player is recognised; the renames noted | Kept for good (the point is to follow a character through a rename), until you delete your data. Never sent. |
| Blacklist offers | Only when you press a button to offer your list: the names of your blacklist, to the player, group, raid or guild you chose. What you receive is added only if you accept | Not stored by the addon beyond the list itself |
| Blacklist | Only if you write one in the options: the names you typed | Until you remove them or delete your data. Never sent. |
| Pseudonyms | The name shown instead of a reviewer's character name, and who you ignore | While the reviewer has reports; the ignore list until you remove it. |
| Your own secret | A random number of your account that is never sent; it makes the short code of your reports | Until you delete your data (a new one is made). |
| Settings | Theme, language, options | Until you remove the file. |

`/karma data` shows how much of each is stored. Nothing is kept outside this file.

## What is sent to other players
Only if sharing is on. Each message goes through the channel `KoWSync` (hidden: it does not appear in your chat).
A report message holds:
- the name of the rated character, or the name of the guild for a guild report;
- the category, the date and time of the report, and your level at that moment;
- a short hash of your guild and a short hash of the rated player's guild (not the names; but anyone who already knows a
  guild's name can check whether it matches);
- your note, at most 190 characters, with offensive words filtered;
- a short code, the first 8 characters of `SHA-256(your account secret | target)`. It lets receivers keep one report per
  account and target. Codes of different targets cannot be linked to each other, and the secret is never sent.

The game adds the name of the character that sent the message. That is how receivers know who wrote the report, and
it cannot be hidden by the addon.

Also sent:
- **Requests.** To show a karma, the addon asks the channel "who has reports about this name?". A request holds only the
  name asked about, and the game adds yours. It is sent when you hover a player (tooltip), open a player's window, join a
  group (for each member), see listings in the Group Finder, and at login (for you, your guild, the members of your group
  and up to 30 players you met recently). The same name is not asked more than once every 10 minutes. **So the other users
  can, if they read the messages, see which names you looked at or grouped with.** This is the part of the addon that
  reveals most about you; turning sharing off stops it.
- A withdrawal, when you remove a report.
- At login and every two hours, a message with the version of the addon (for the "new version" notice).

**Not sent**: the identifiers of the characters you met, your real name, e-mail, Battle.net account, other characters of yours, your activities, your trades, your
settings, your karma, the times or places you played, the report you have not written.

## What other users can see
- The names you ask about (see "Requests" above), with your character name.
- Your reports, with your character name, if they have the addon and sharing on and they were online (or asked for the
  reports of that player later).
- In the window, a report of someone else does **not** show the reviewer's name: it shows a pseudonym (for example
  `Murloc#0014`), the reviewer's karma rounded to the hundred, and the tendency of that reviewer to write positive or
  negative reports. The pseudonym is made on each computer and is different for every user, so two people cannot compare
  them. It is a convenience for readers, not protection for the writer: the name is in the message, and a person who
  modifies the addon can read it.
- The reports about **you** are visible to everybody, like your karma in the tooltip.

## How long it lasts, and how to remove it
- **Reports lose weight** after 3 months, and are ignored after a year; they are deleted a month later from each computer.
- **You can remove a report** during the hour after you wrote it (the removal is sent).
- **Delete my data** (options, General, or `/karma data delete`, with a confirmation) withdraws all your reports in the
  same way and clears everything the addon stored: reports, players played with, activities, trades, the secret. The
  settings stay.
- You can also stop sharing at any time (options, or `/karma sync off`): nothing more is sent or received.
- Uninstalling the addon and deleting its file in `WTF/Account/<account>/SavedVariables` removes everything on your computer.

## Limits you should know
- There is no central copy, so no one, including the developer, can delete a report from the computers of other players.
  That is why withdrawals and the expiry exist. A player who modifies the addon can keep reports for longer.
- Nothing in the addon is protected against a user who changes the code or the saved file on his own computer.
- A report about a character stays about that name: if the game renames or transfers a character, the old reports follow
  the name, not the person. Your own addon notes a rename (see "Character identifiers"),
  but only for you.
- If you are the **subject** of a report you think is false or abusive, you cannot delete it; you can ask the writer to
  withdraw it, and report abuse (below). Reports expire.

## The debug report
In the beta, a window asks from time to time to send the debug report. The addon never sends it: it opens a page with the
text, which you can read, and you copy it and post it yourself, or not. It holds settings, counts, versions and the
state of the addon's own functions, and for the identifiers only their shape. Read it before posting, and remove
anything you do not want to share. *Don't ask again* turns the window off.

## Questions, corrections, removal requests
Open an issue on https://github.com/Aphrodite2430/KarmaOfWarcraft/issues or write on Discord:
https://discord.gg/7tfKq2wEM8. The developer can help with the addon and its documents; he cannot delete data held by
other players.

## Changes
This notice changes when what the addon sends or stores changes, and the date of the change is in `CHANGELOG.md`. The
consent window has a version number: when its text changes because of what is sent, everybody is asked again, and nothing is
shared until they answer.
