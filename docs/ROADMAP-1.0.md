# Road to 1.0.0

Status: a working list, updated as we go. Three groups: what we can do now, what we can do but must wait for
something, and what depends on somebody else.

## 1. We can do it now
- [x] The recent players divided by activity (0.32.0). Left: the raid check with lockout ids (see "wait").
- [x] A version number for the saved data, with migrations; a command that deletes all your own data (0.33.0).
- [x] A way to ignore a reviewer, locally (0.34.0): on the report, by pseudonym; see `docs/DESIGN-REVIEWERS.md`.
- [x] Everybody asked again for the consent (0.38.1): the text before 0.38.0 was incomplete; the consent now has a version number.
- [ ] Automatic discount of extreme one-sided reviewers (needs tester data for the thresholds).
- [x] The protocol compatibility rules (0.36.0): `docs/PROTOCOL.md`. Still to do at 1.0.0: protocol number 4, data format 2 that wipes the 0.x data (clean start), `V` also in the old format.
- [x] Privacy notice and a page of frequently asked questions (`docs/PRIVACY.md`, `docs/FAQ.md`). Maybe later: a page in the options with the same text. To decide: the consent window says "nothing else from your game is sent", but the requests reveal looked-up names (see `docs/PRIVACY.md`); the text should say so.
- [x] Performance with a simulated raid of 40 players, and the growth of the saved data (0.36.0): `docs/PERFORMANCE.md`. Still open: a cap on the total number of stored reports; the real raid measurement.
- [x] Renamed or transferred characters (0.37.0): recognised locally by the game's identifier (`Guids.lua`), "Formerly X" on the page, play time carried over; shared reports stay with the name. Collecting evidence (debug report, request window). Your own reports follow your character (0.38.0). Still to decide with that evidence: whether to put the identifier into the shared reports after 1.0 (additive).

## 2. We can do it, but we must wait for something
- [ ] Raids: compare the lockout ids before and after the weekly reset (needs the reset; then close the raid part).
- [ ] The boss counter in dungeons (needs a session in which a boss is killed).
- [ ] Long notes: a second player with 0.31.1 or later, to see the second message arrive.
- [ ] Remove the test tools (`/karma calendar`, `/karma debug consent`, the place and creature probes, the detailed
      channel timeline): after the list by activity is confirmed with real data.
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
- A legal check of the privacy notice, if wanted.
