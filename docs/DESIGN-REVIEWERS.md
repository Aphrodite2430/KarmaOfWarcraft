# Reviewers: pseudonyms, tendency, ignore

Decided with the maintainer on 30 December 2026. Status: implemented in 0.34.0 (`Alias.lua`).

## Why not names
- Reviews are anonymous so that nobody fears retaliation for an honest negative report. In a small, realm-less
  community a name next to a report invites revenge.
- But the name is not secret: the game adds the sender to every addon message and the addon stores it per report. The
  consent text says it ("other users can technically see which character sent a message"). This is pseudonymity, not
  anonymity against someone who reads the channel.
- Against one-sided reviewers we want a visible warning that does not reveal who they are.

## What is shown
- Next to each report written by somebody else: a pseudonym (`Murloc#0014`) and the reviewer's karma **rounded to the
  hundred**. Exact karma next to a pseudonym would let anybody find the person with that score.
- The pseudonym is derived from `SHA-256(your account secret | "alias" | reviewer key | attempt)`, so it is the same
  every time on this computer, different on every other computer, and cannot be linked to a name. Collisions are
  avoided with a stored table (`ns.db.aliases`). 24 classic creatures (English names in every language) x 10000 numbers.
- On the page of a player: *Tends to leave reports: Positive|Negative (X/Y)*, X = reports of that kind among the Y reports
  of that player that you have received (players and guilds); a tie is Positive. Hidden if there are none.

## Ignore
- The button is on the **report** (on the pseudonym), not on the person's page. If it were by name, ignoring a suspect
  and seeing a report disappear (or a score change) would tell you who wrote it: anybody who receives a bad report could
  try the suspects one by one.
- For the same reason the *tendency* line does **not** change when somebody is ignored, and the options list shows
  pseudonyms only.
- An ignored reviewer's reports are skipped in `Entries` (Core.lua): they leave every score, list and tooltip. They stay
  stored, so ignoring can be undone. Your own reports are never skipped.
- Local only, nothing is sent. 200 ignored reviewers at most.

## Known limits
- A player with several characters spreads reports over several reviewers and gets around the statistics. What limits it:
  you must have played with the target, the level rule, one report per target, witnesses.
- Statistics are computed from what this computer has received: two users can see different numbers.
- Someone who watches a page can still correlate a new report with a change of the tendency line of a suspect. Weak,
  and it needs patience.
- Automatic discount of extreme reviewers: not done yet; the thresholds need data from testers.
