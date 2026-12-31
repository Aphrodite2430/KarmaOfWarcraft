# Road to 1.0.0

Status: a working list, updated as we go (last update 31/12 after 0.41.0). Three groups: what we can do now, what we can do
but must wait for something, and what depends on somebody else.

## 1. We can do it now
- [x] The recent players divided by activity (0.32.0).
- [x] A version number for the saved data, with migrations; a command that deletes all your own data (0.33.0).
- [x] A way to ignore a reviewer, locally (0.34.0): see `docs/DESIGN-REVIEWERS.md`.
- [x] Everybody asked again for the consent (0.38.1); the consent has a version number.
- [x] The protocol compatibility rules (0.36.0): `docs/PROTOCOL.md`.
- [x] Privacy notice and a page of frequently asked questions (`docs/PRIVACY.md`, `docs/FAQ.md`).
- [x] Performance with a simulated raid of 40 players, and the growth of the saved data: `docs/PERFORMANCE.md`; a section for a big blacklist was added.
- [x] Renamed or transferred characters (0.37.0, 0.38.0): `Guids.lua`.
- [x] Personal blacklist (0.40.0): `docs/BLACKLIST.md`.
- [x] Offer the blacklist to a player, group, raid or guild (0.41.0), with the source of every name; prefix `KoWB` version 2.
- [x] A general review of the whole addon (31/12): fixes, and tests for the tooltip, the menu, the options buttons and every slash command.
- [x] Simulation of the episode constants (31/12): `tools/simulate_episodes.py`, `docs/SIMULATION-EPISODES.md`. Result: keep the constants until there is data; the weak point is a late report that starts a second episode of the same event.
- [x] The research on the ignore list of the game: the function is open to addons (not protected), the limit is 50 places, and calling AddIgnore on a name that is already ignored removes it (the addon checks first). Blizzard can disable any addon feature as it sees fit, as for every other one.
- [ ] Automatic discount of extreme one-sided reviewers (needs tester data for the thresholds).
- [ ] A cap on the total number of stored reports.
- [ ] The consent window and the privacy text: say that the blacklist is offered only when the player presses a button (`docs/PRIVACY.md` already does).
- [ ] Decide how to treat the source "Discord Community Server": today anybody can write it by hand on invented names (the addon cannot verify it). Option: accept it only from a text with the community date line, or leave the wording as it is.
- [ ] A way to refuse one sender for good ("never from this player") on top of the 10 minutes of silence after a decline.
- [ ] At 1.0.0: protocol number 4, data format 2 that wipes the 0.x data (clean start), `V` also in the old format. Freeze also the offer format (`KoWB` 2) and the line format `Name Surname-Source` (the public list uses it). Decide whether the time of the event goes into the report (see `docs/SIMULATION-EPISODES.md`).

## 2. We can do it, but we must wait for something
- [x] Raids: the lockout ids before and after the weekly reset (Hyjal Summit 22530519 became 23696482). The raid part is closed (the boss counter inside a raid did not count: 0/13 against 8/13 saved; not needed).
- [x] The boss counter in dungeons: the log of 29/12 (Halls of Thanes) has the session with the boss kills.
- [ ] Long notes: a second player with 0.31.1 or later, to see the second message arrive.
- [ ] Tune the episode constants: the simulation is done; the real delays of the reports will decide (data of the testers).
- [ ] Performance in a real raid, and freeze the protocol: both need the spread of the addon; as a beta, CurseForge limits it. They wait for the stable release.
- [ ] Two weeks without Lua errors in the reports of the testers (so far no critical error).
- [ ] The ignore list of the game with more than 50 names (only tested with a fake list): add filler names in game and run the sync.
- [ ] Blacklist with a second player, as soon as the last version is published: the whisper to a name without a server, the group, raid and guild channels, the window on the other side, the sources written after an accept.
- [ ] Publish the Discord list in the new format (`Name Surname-Discord Community Server`) only after 0.41.0 is released (0.40.0 would read the hyphen as part of the name).
- [x] The Group Finder column of a group with a listed member works.

### The last step, all together
Not to be proposed before everything above is closed:
- [ ] Remove the test tools (`/karma calendar`, `/karma debug consent`, the place and creature probes, the trade probe, GUID sampling, the detailed channel timeline); the debug lines of the blacklist may stay, they are only counters.
- [ ] The `release` channel in the workflow, remove "Closed beta" from the `.toc`, check the interface number of the game.
- [ ] The description of CurseForge: it is pasted by hand. `docs/CURSEFORGE.md` (copy in the outputs) is already up to date with the blacklist and the recent players by activity; give it to the owner at the release and check it once more then.

## 3. It depends on somebody else
- Testers: at least a few dozen players exchanging reports (it will come with time).
- Native speakers to review the translations (secondary: the change is quick and can be done later).
- The game: changes of functions or hidden values, the interface number of each patch, how renamed characters behave (cannot be tested on demand).
- CurseForge: approval of the files; the blacklist is inside the policy (the user turns it on, it does not come with the download).
- The community that keeps the public list on Discord: format and updates (the owner tells us when they change it).
