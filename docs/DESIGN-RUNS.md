# Recent players by activity (design notes)

Status: **0.31.0 records the runs** (`Runs.lua`, shown only in `/karma report`). The new list is the next step.

Goal: divide the recent players by activity ("run") so that they are easier to remember when rating later.

## Decisions taken
- The list gets a switch **By run / By player**. *By player* is the flat list that exists today.
- Each run is a section with its name, kind, day and time, and the number of players. Every section can be
  **collapsed**, and **closed** (clears that run).
- **Trades** are events kept in a section of their own (zone and time), not runs. A person who also played a run
  shows a small tag.
- A person who appears in several sections has **one rating**: after rating, every appearance shows "Rated: X", so the list
  remembers what the group was like. This holds for **dungeons and raids only**: their section goes when all its
  players are rated (changed in 0.41.0, a middle way between "always stay" and "leave at once"). In trades, battlegrounds,
  arenas, the open world and "other players" a rated player leaves at once. A rating old enough to be asked again (1 day, 7 for
  guildmates) counts as to do. The
  rated player is also in *Just rated* for an hour.
  The "x" of a row hides the person in that run only.
- Raids with many players show the first ones and "+ N more", on request.
- **The part outside an instance does not count** (a group formed in a city that then enters a dungeon).
- **Groups in the open world** stay as a section for now (name of the zone where the group formed); to be reviewed.

## How a run is recognised (from what Forever gives, tested with `/karma report`)
- Inside an instance: `IsInInstance()` is reliable and gives the kind (`party`, `raid`). The zone name and the
  difficulty lag behind at the change: read them about 3 seconds later, never decide "inside or outside" from the
  zone name. The map id of `GetInstanceInfo()` is the same for every run (and is the continent outside), so it
  does not identify a run. `maxPlayers` is always 0: use the real group size.
- **Raids:** the saved instances (`GetSavedInstanceInfo`) have a lockout id, found by name and difficulty. One lockout
  id = one run; the reset gives a new id. The lockout may only appear after the first boss: until then use the instance
  and the reset time, and switch to the id when it exists.
- **Dungeons:** no lockout and the creature GUIDs are hidden. Rule: re-entering within **10 minutes** is the same run. If
  the time spent inside was **more than 15 minutes**, ask the player whether it is the same run or a new one, because an
  instance can be reset by leaving it for a few seconds. A manual reset by the leader prints a system message
  (`INSTANCE_RESET_SUCCESS`), which also closes the run (being checked by the probe).
- Open world: a group does not split when the zone changes.

## Still to verify with the probe
- Does the reset message arrive and in which text? Does the lock time inside an instance say something useful?
- Do the names of the group members stay readable inside instances (roster lines)?
- The sync channel around instance changes (timeline in the report): refused sends (result 9), a "left channel" notice.
