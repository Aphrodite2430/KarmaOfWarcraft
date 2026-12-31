# Road to 1.0.0

Status: a working list, updated as we go. Three groups: what we can do now, what we can do but must wait for
something, and what depends on somebody else.

## 1. We can do it now
- [x] The recent players divided by activity (0.32.0). Left: the raid check with lockout ids (see "wait").
- [x] A version number for the saved data, with migrations; a command that deletes all your own data (0.33.0).
- [x] A way to ignore a reviewer, locally (0.34.0): on the report, by pseudonym; see `docs/DESIGN-REVIEWERS.md`.
- [x] Everybody asked again for the consent (0.38.1): the text before 0.38.0 was incomplete; the consent now has a version number.
- [ ] Automatic discount of extreme one-sided reviewers (needs tester data for the thresholds).
- [x] The protocol compatibility rules (0.36.0): `docs/PROTOCOL.md`. Still to do at 1.0.0: protocol number 4, data format 2 that wipes the 0.x data (clean start), `V` also in the old format. To freeze too: the blacklist offer format (`KoWB` 2) and the line format `Name Surname-Source`, because the public list on Discord uses it.
- [x] Privacy notice and a page of frequently asked questions (`docs/PRIVACY.md`, `docs/FAQ.md`). Maybe later: a page in the options with the same text. To decide: the consent window says "nothing else from your game is sent", but the requests reveal looked-up names (see `docs/PRIVACY.md`); the text should say so.
- [x] Performance with a simulated raid of 40 players, and the growth of the saved data (0.36.0): `docs/PERFORMANCE.md`. Still open: a cap on the total number of stored reports; the real raid measurement.
- [x] Personal blacklist (0.40.0): a text with one name per line, shown as "Blacklist" instead of the karma everywhere, warning in the group, optional ignore list of the game; nothing is sent. `docs/BLACKLIST.md`.
- [x] Offer the blacklist to a player, group, raid or guild (0.41.0): only by choice on both sides; every name carries its source (you, the sender, "via" the origin, Discord Community Server); prefix `KoWB` version 2.
- [x] A general review of the whole addon before 1.0.0 (31/12): three fixes, tests for the tooltip, the menu, the options buttons and every slash command.
- [ ] Decide how to treat the source "Discord Community Server": today anybody can write it by hand on invented names (the addon cannot verify it). Option: accept it only from a text that carries the community date line, or drop the claim of authenticity from the wording.
- [ ] A way to refuse one sender for good ("never from this player") on top of the 10 minutes of silence after a decline.
- [ ] Ask CurseForge support whether the blacklist and its public list are acceptable (the message is to be written and sent by us).
- [ ] The consent window and the privacy text: say that offers of the blacklist are sent only when the player presses a button (the text is in `docs/PRIVACY.md`, the window is not updated yet).
- [x] Renamed or transferred characters (0.37.0): recognised locally by the game's identifier (`Guids.lua`), "Formerly X" on the page, play time carried over; shared reports stay with the name. Collecting evidence (debug report, request window). Your own reports follow your character (0.38.0). Still to decide with that evidence: whether to put the identifier into the shared reports after 1.0 (additive).

## 2. We can do it, but we must wait for something
- [x] Raids: the lockout ids before and after the weekly reset (31/12, Hyjal Summit: 22530519 became 23696482 after the reset and re-entry). The raid part is closed. Still true: the in-instance boss counter did not count (0/13 while the lockout said 8/13).
- [ ] The boss counter in dungeons (needs a session in which a boss is killed).
- [ ] Blacklist, with a second player: the whisper to a name without a server, the group, raid and guild channels, the window on the other side, the sources written after an accept (the first test is with two of your own characters).
- [ ] Blacklist, in the game: the ignore list with more than 50 names (the limit is only tested with a fake list) and the Group Finder column of a mixed group.
- [ ] Publish the Discord list in the new format (`Name Surname-Discord Community Server`): only after 0.41.0 is released (0.40.0 would read the hyphen as part of the name).
- [ ] Long notes: a second player with 0.31.1 or later, to see the second message arrive.
- [ ] Remove the test tools (`/karma calendar`, `/karma debug consent`, the place and creature probes, the detailed
      channel timeline; the debug lines of the blacklist may stay, they are only counters): after the list by activity is confirmed with real data.
- [ ] Tune the episode constants (24 hours, +25%, cap x2): needs data of the testers.
- [ ] Performance in a real raid: needs a raid with the addon.
- [ ] Freeze the protocol: after seeing the traffic with more users.
- [ ] Two weeks without Lua errors in the reports of the testers.
- [ ] Last: the `release` channel in the workflow, remove "Closed beta" from the `.toc`, update the CurseForge
      description (see `docs/RELEASING.md`), check the interface number of the game.

## 3. It depends on somebody else
- Testers: at least a few dozen players exchanging reports.
- Native speakers to review the translations (the ones in Italian, French, German and Russian were written by Claude).
- The game: changes of functions or hidden values, the interface number of each patch, how renamed characters behave.
- Blizzard: can disable any addon feature (see "Blizzard's UI add-on policy" in `docs/RELEASING.md`).
- CurseForge: approval of the files and the public state of the project; GitHub: the time of the runners.
- A legal check of the privacy notice, if wanted; now also of the blacklist (names of players in a list that the addon can pass on) and of the public list on Discord, which is not ours.
- Blizzard and the game: whether an addon may fill the ignore list on its own in WoW: Forever (it works, but the policy is not known); how the game treats whispers and addon messages to names without a server.
- The community that keeps the public list on Discord: its format and its updates.
- CurseForge: the answer about the blacklist; the description is pasted by hand at the release (the pending text includes the blacklist).
