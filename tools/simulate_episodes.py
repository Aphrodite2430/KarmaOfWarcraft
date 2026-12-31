#!/usr/bin/env python3
"""Simulation of the episode rule of the karma (Core.lua, AssignShares).

Reports about the same target and the same category that fall inside one window are ONE episode: it counts once, plus a bonus
for every other witness, up to a cap, and the value is shared among the reports. This script replays that rule on made-up
situations and compares the constants that are in the addon (24 hours, +25%, cap x2) with other choices. It does not read or
change the addon: the constants stay as they are until there is data of the testers.

The numbers it prints are MULTIPLIERS of the weight of the category (1.0 = one report counted in full). For a ninja
(weight -75) a multiplier of 2.0 is -150 points.

Run:  python3 tools/simulate_episodes.py
"""
import random
import statistics

HOUR = 3600
DAY = 24 * HOUR


def episodes(times, window, bonus, cap, mode):
    """Total multiplier of a list of report times (seconds) of ONE category on ONE target.
    mode 'anchored': the window starts at the first report of the episode (what the addon does).
    mode 'chain': the episode goes on while the next report is within the window of the PREVIOUS one."""
    ts = sorted(times)
    total, i = 0.0, 0
    while i < len(ts):
        j = i
        while j + 1 < len(ts):
            ref = ts[j] if mode == "chain" else ts[i]
            if ts[j + 1] - ref <= window:
                j += 1
            else:
                break
        n = j - i + 1
        total += min(cap, 1 + bonus * (n - 1))        # the shares of an episode add up to this
        i = j + 1
    return total


SETS = [
    ("current: 24 h, +25%, cap x2", dict(window=24 * HOUR, bonus=0.25, cap=2.0, mode="anchored")),
    ("48 h window", dict(window=48 * HOUR, bonus=0.25, cap=2.0, mode="anchored")),
    ("72 h window", dict(window=72 * HOUR, bonus=0.25, cap=2.0, mode="anchored")),
    ("24 h, chained", dict(window=24 * HOUR, bonus=0.25, cap=2.0, mode="chain")),
    ("cap x3", dict(window=24 * HOUR, bonus=0.25, cap=3.0, mode="anchored")),
    ("+15%, cap x1.5", dict(window=24 * HOUR, bonus=0.15, cap=1.5, mode="anchored")),
    ("48 h, +25%, cap x2.5", dict(window=48 * HOUR, bonus=0.25, cap=2.5, mode="anchored")),
]


def mc_event(n, params, runs=20000, seed=1):
    """One real event seen by n witnesses. 70% report within hours (mean 2 h), 30% report later, in the next 3 days
    (they log in later, after the reset, after the raid night). Returns mean and 95th percentile of the multiplier."""
    rnd = random.Random(seed)
    out = []
    for _ in range(runs):
        ts = []
        for _ in range(n):
            if rnd.random() < 0.7:
                ts.append(rnd.expovariate(1 / (2 * HOUR)))
            else:
                ts.append(rnd.uniform(0, 3 * DAY))
        out.append(episodes(ts, **params))
    out.sort()
    return statistics.mean(out), out[int(0.95 * len(out)) - 1]


def table(title, rows, header):
    print("\n" + title)
    print("-" * len(title))
    w = max(len(r[0]) for r in rows)
    print(header[0].ljust(w) + "  " + "  ".join(h.rjust(9) for h in header[1:]))
    for r in rows:
        print(r[0].ljust(w) + "  " + "  ".join(("%.2f" % v).rjust(9) for v in r[1:]))


def main():
    # 1. one event, everybody reports within the hour
    rows = []
    for name, p in SETS:
        rows.append([name] + [episodes([k * 60 for k in range(n)], **p) for n in (1, 3, 5, 10, 40)])
    table("1. One event, all the witnesses report within the hour (multiplier of the weight)", rows,
          ["", "1 witness", "3", "5", "10", "40"])

    # 2. one event, but the witnesses report over the next days
    rows = []
    for name, p in SETS:
        m10, p10 = mc_event(10, p)
        m40, p40 = mc_event(40, p)
        rows.append([name, m10, p10, m40, p40])
    table("2. One event, witnesses report over up to 3 days (30% of them late): what one event can cost", rows,
          ["", "10: mean", "10: p95", "40: mean", "40: p95"])

    # 3. a person who repeats the behaviour: one event a day, each with 3 witnesses within the hour
    rows = []
    for name, p in SETS:
        r = []
        for days in (2, 5, 10):
            ts = [d * DAY + k * 600 for d in range(days) for k in range(3)]
            r.append(episodes(ts, **p))
        rows.append([name] + r)
    table("3. The same behaviour again, one event a day with 3 witnesses (it should keep costing)", rows,
          ["", "2 days", "5 days", "10 days"])

    # 4. made-up reports against a player: k reporters, all in one hour / one a day
    rows = []
    for name, p in SETS:
        r = []
        for k in (5, 10, 20):
            r.append(episodes([i * 120 for i in range(k)], **p))
        for k in (5, 10, 20):
            r.append(episodes([i * (DAY + 3600) for i in range(k)], **p))
        rows.append([name] + r)
    table("4. Made-up reports: k reporters in one hour (left) or one every 25 hours (right)", rows,
          ["", "5 / 1h", "10 / 1h", "20 / 1h", "5 / 25h", "10 / 25h", "20 / 25h"])

    print("""
How to read it
- Table 1: the cap is reached with 5 witnesses and nobody gets more than x2 for a single night, however big the raid.
- Table 2: when the witnesses report late, an event that falls into two windows counts twice: the current rule can charge
  more than x2 for ONE event (compare the p95 column with the cap).
- Table 3: the repetition must cost. A chained window (the episode goes on while reports keep coming) merges reports of
  consecutive days into one and forgives the habit; the anchored window does not.
- Table 4: against made-up reports the window does nothing once they are spread over days: that defence is not in the episode
  rule but in the other rules (a report needs time played together or a trade, a minimum level, one account counts once).
""")


if __name__ == "__main__":
    main()
