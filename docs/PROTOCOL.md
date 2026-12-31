# Sync protocol

What the addons say to each other, and the rules for changing it. The code is `Sync.lua` (sending, receiving) and
`Update.lua` (version notice). Keep this file up to date with every change of the protocol.

## Transport
- Hidden chat channel `KoWSync`, addon message prefix `KoW`. One message per line, at most 255 bytes (the code keeps
  to 250). Fields are separated by `;`, so no field can contain one (notes are cleaned).
- The reviewer is **never in the payload**: it is the sender, whose name the game stamps on the message. Only first-hand
  reports are accepted; nobody can speak for somebody else.
- First field: the protocol number, now `3`. Messages with another number are ignored.

## Messages (protocol 3)
| Kind | Fields after `3;<kind>;` | Meaning |
|---|---|---|
| `R` | player; category; created; modified; reviewerLevel; targetLevel; reviewerGuildHash; targetGuildHash; note; token | a player report (`token` optional, last) |
| `N` | player; created; modified; note | the whole note of a long report (the `R` carries the first 50 characters) |
| `D` | player; created; modified | the reviewer withdrew a report |
| `Q` | player | "who has reported this player?" |
| `GR` | guildKey; category; created; modified; reviewerLevel; reviewerGuildHash; note; token | a guild report |
| `GN` | guildKey; created; modified; note | the whole note of a long guild report |
| `GD` | guildKey; created; modified | a guild report withdrawn |
| `GQ` | guildKey | "who has reported this guild?" |
| `V` | version | the addon version of the sender, e.g. `0.35.1` |

- Player: `Name-Surname`. guildKey: `Guild Name#ruleset` (`normal`, `pvp`, `rp`, `rppvp`, `hc`); only guilds of the
  receiver's own ruleset are accepted.
- Times are Unix seconds. A report can be edited for one hour after it was created (`modified - created`), a new report
  about the same target needs an hour; receivers tolerate 15 minutes of clock difference.
- `token`: the first 8 hex characters of `SHA-256(accountSecret|target)`: one voice per account and target; tokens of
  different targets cannot be linked.
- Category ids today: players `helpful skilled reliable teamplayer mechanics leaver toxic scam`; guilds
  `g_org g_friend g_fair g_help g_drama g_toxic g_leader g_scam`. Four good and four bad ones on each side. Three pairs were
  merged: `afk` into `leaver`, `ninja` into `scam`, `g_loot` into `g_scam` (the ids that stay keep the weight that older
  versions gave them: -25, -100, -100). The old ids are still accepted and read as the merged category, and are stored and
  sent with the current id. A version that does not know `teamplayer` or `g_help` stores the report and does not count it
  (see the rule on unknown categories). **Weights, decay and episode rules are not in the protocol**: each client computes
  the scores from the raw reports.
- Limits on the receiver: 1000 stored reports per sender (at the limit the oldest report of that sender is replaced by
  the new one and the chat says so once per session, asking to report it), an incoming bucket per sender (burst 40, 2 per second), levels
  checked (reviewer minimum, similar to the target), no self reports.
- `V` is sent at the login sync and every two hours. A newer version is notified when two different users report it
  (`Update.lua`).

## Blacklist offers (prefix `KoWB`, version 2)
Not part of the sync protocol: another addon prefix, sent by whisper, party, raid, instance chat or guild, only when a player
presses a button. `2;H;<id>;<names>;<chunks>` announces an offer; `2;D;<id>;<n>;<entry>;<entry>...` carries message n; an entry is `Name Surname` or `Name Surname=Origin` (a guild: `{Guild Name}` or `{Guild Name}=Origin`) (`D` = Discord Community Server). The
receiver never acts before the player answers a window. See `docs/BLACKLIST.md`.

## Rules for changing it (from 1.0)
1. **Only additions**: new kinds of message, new fields at the **end** of a message, new category ids. Never reorder,
   remove, or change the meaning of a field that exists.
2. **The protocol number stays.** Changing it cuts off every older client. If it is ever unavoidable it is a major
   version (x.0.0), announced on Discord, with both numbers accepted for a time.
3. **Receivers are tolerant**: they ignore kinds they do not know and fields beyond the ones they know, and they check
   strictly only the fields they understand. Extra fields never make a message invalid.
4. **Categories**: ids are never renamed or removed. A category that the receiver does not know is **stored but not
   counted or shown**, so it is ready when the addon is updated (its id must be 1-24 characters: letters, digits, `_`).
   A new category is added in one release and sent by others only after the support window below.
5. **Channel and prefix are fixed.** More capacity is added with an additional channel, never by changing this one.
6. **Trust rules do not change silently**: the reviewer is the sender, one voice per account and target, one hour of
   editing, limits per sender. A change in them is a protocol change and is written here.
7. **Golden messages**: the tests (`harness`, block "golden messages") contain one example of every message and of the
   variants that older versions send. A new version must read all of them.

## Support window
A client stays valid for **two release versions**: something added in release N (a field, a kind, a category) is
optional until release N+2; only then may a client without it be treated as outdated, and never before the notice about
the newer version has been shown for those two releases.

## Freezing
Until the freeze, the format may still change. The freeze is the moment these rules start to bind: the format as it is
then becomes the one that stays.

**Plan (proposed, to be confirmed): the freeze is 1.0.0.** At 1.0.0:
- the protocol number goes to `4`, so that the test versions (0.x, protocol 3) and 1.0 do not mix: the reports of the
  test period are not accepted any more;
- the saved data gets format 2 and its step deletes the reports, the played-with list, the activities and the trades
  of the 0.x period (the settings stay), for a clean start; the chat says it once;
- 1.0 clients also send `3;V;<version>` in the old format, so that 0.x clients learn from the notice that 1.0 exists;
- from then on the rules above apply to protocol 4.
