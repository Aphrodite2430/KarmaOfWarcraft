# Performance: a raid of 40

How it was measured: `tests/perf_raid.lua` (run it from the `tests` folder: `texlua perf_raid.lua`). It loads the addon with
the game's functions replaced by stand-ins, builds a database like the one of a player after some weeks of play (5000
players with reports, 1500 played with), puts 39 other players in a raid and measures what the addon does. **What it
measures is the Lua code of the addon, on a different interpreter from the game's**: the numbers are for comparing and
for finding what grows, not milliseconds you will see in the game. The game's own functions are replaced by stand-ins, so
their cost is only counted (number of calls), and the windows are stand-ins too.

Measured on 30 December 2026, version 0.36.0 (after the fix below).

| What | Result |
|---|---|
| Saved data, 5000 players with reports + 1500 played with | 2.9 MB as a file, 7.9 MB in memory |
| Clean-up at login (`PruneOld`) with that data | 7 ms |
| One roster event in a raid of 40 | 0.5 ms, about 600 calls to the game's functions |
| Periodic tick (every 15 s) in a raid of 40 | 0.2 ms, about 400 calls to the game's functions |
| Three hours in an instance (720 ticks) | 130 ms in all, no memory growth, 1 activity with 39 players |
| List by activity: build + pages | 7 ms |
| 40 players announcing their last 40 reports (1600 messages) | 23 ms; before the fix 680 ms |
| Memory of 1600 received reports | 1.1 MB (about 700 bytes each) |
| Debug report | 4 ms |

## What it found
- **Fixed in 0.36.0: every report that arrived while you were in a group re-checked the whole group** (all the members,
  with their scores) and so did every roster event. In a raid 1600 messages cost 680 ms, 30 times more than outside a
  group. Now the check is asked for many times but runs once, a second after the first request: the same 1600 messages
  cost 23 ms.
- Nothing grows with time in the raid: the activity keeps at most 45 members and the tick has a fixed cost.
- The saved data is the thing that grows. Reports expire after a year, but with many users on the channel each client
  stores the announcements of all of them (up to 1000 per sender). With 5000 players it is about 3 MB as a file; the
  game's limit is not a hard number, but loading time of the saved variables is paid at every login and every `/reload`.
  **To decide with real data**: a cap on the total number of stored reports (the oldest go first), and how many
  announcements each client makes (`ANNOUNCE_MAX`, 40).
- The traffic warning ("very high incoming traffic", more than 600 messages in a minute) would show if 40 players of
  the same raid log in during one minute. It appears at most once every 30 minutes, and it asks for a report: it is
  what we want to know. Real traffic of the testers so far: a peak of 117 messages per minute.

## Version 0.37.0
Each periodic tick now also reads the identifier of each group member (one more call per member, 39 in a raid) to
recognise renamed characters. In the simulation the tick went from 0.2 to 0.3 ms; there the identifier function is
missing, so the number includes the cost of the failed call and is an upper bound for the Lua side.

## Not measured
- The game's own cost of the calls (about 600 per roster event). Test in a real raid with the addon: look at the
  addon CPU usage with the game's tools, and compare with and without.
- Drawing the windows (here they are stand-ins) and the Group Finder panel with many groups.
