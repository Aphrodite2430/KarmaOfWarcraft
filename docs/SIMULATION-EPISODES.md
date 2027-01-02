# Simulation of the episode rule

Made with `tools/simulate_episodes.py` (31/12), before there is data of the testers. It replays the rule of `Core.lua`
(`AssignShares`) on made-up situations and compares the constants in use (24 hours, +25% for every other witness, cap x2) with
other choices. Nothing in the addon was changed. The numbers are multipliers of the weight of the category: for a ninja
(-75 when this was written; the merged category *Ninja looting / scam* is now -100), x2 is -150 points (now -200).

The model of the delays is an assumption: 70% of the witnesses report within a few hours (mean 2 h), 30% later, up to 3 days
(they log in after the reset, after the raid night). The data of the testers will replace it.

## What it shows
1. **One night, everybody reports at once.** The cap is reached with 5 witnesses: x2 whatever the size of the raid. All the
   variants with cap x2 are the same here.
2. **One event, witnesses reporting over several days.** The window starts at the first report, so a late report starts a
   second episode of the same event. With the current rule one real event seen by 10 witnesses costs x3.4 on average (x4.5 at
   the 95th percentile), by 40 witnesses x5.2 (x6). That is more than the x2 that the rule is meant to give, and the text of the
   CurseForge page says "150 points, not 675" for a ninja. A window of 48 hours brings it to x2.7 / x3.6, 72 hours to x2.0.
3. **The same behaviour, again and again.** One event a day with 3 witnesses: 10 days cost x13.5 now, x9.3 with 48 hours,
   x6.0 with 72 hours. A window that goes on while reports keep coming ("chained") merges consecutive days into one episode:
   x2 for ten days, which forgives the habit. It is the wrong direction.
4. **Made-up reports.** In one hour they are capped at x2 like the real ones. Spread one every 25 hours the window does
   nothing (10 reporters = x10). The defence there is in the other rules (time played together or a trade, minimum level,
   one account counts once, ignoring a reviewer), not in the episodes.

## The trade-off
A longer window protects a single event from being counted twice (point 2) but discounts the repetition (point 3). The two
cannot both be satisfied by changing a constant: the window cannot tell "the same night, reported late" from "another night".

## What to do
- Keep 24 h, +25%, x2 until there is data: how late the reports really come is the number that decides.
- If the data shows many late reports, the first candidate is 48 hours (it halves the problem of point 2 and keeps most of
  the cost of the repetition).
- A better rule would need the time of the event in the report (not in the protocol today): that is a change for protocol 4,
  to decide before the freeze.
