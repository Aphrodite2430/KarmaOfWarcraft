# Changelog

## 0.20.0 - closed beta 1

### Packaging
- Library loading moved to `embeds.xml` in the addon folder; the `.toc` switches it on only in packaged builds, so a git
  checkout (without libraries) no longer logs missing files.
- `.pkgmeta`, GitHub workflows (check and release), issue templates, `docs/RELEASING.md` and `docs/CURSEFORGE.md`,
  translation check and zip builder in `tools/`.
- README: beta notice, install instructions, privacy and Blizzard policy sections, how to report problems.

### Added
- **Quick rating:** a view that goes through the players you played with and have not rated yet, one at a time
  (category buttons, optional note with counter, *Submit and next*, *Skip*). The reminder's *Rate players* button opens it;
  it is also in *Recent players* and as `/karma quick`.
- **Empty states and first start:** a welcome guide on the first opening (the `?` button shows it again) and clearer
  messages when there are no reports, when a search finds nothing and when a player cannot be rated yet.
- **Score reliability:** scores from fewer than 3 reports are drawn in paler colours, marked *low confidence* in the
  window and in tooltips.
- **Tooltips** on every control of the window and the options, and on each category (weight and how reports age).
- **Confirmation** next to the *New report* title after saving or removing a report.
- **Character counter** on notes (12/50).
- **Icons next to scores:** a tick above the starting karma, a cross below it, so the meaning does not depend on colour
  alone. Option "Icons next to scores" (on by default).

## 0.19.10

### Fixed
- Characters are identified by name **and surname** (`Name Surname`, unique across all rulesets). 0.19.9 treated the surname as a suffix shared by everyone: reverted.
- Keys are stored as `Name-Surname`; names typed or received with a space are converted, and the surname is shown wherever a name is shown.
- Sync: the sender of a channel message (`Name Surname`) becomes the reviewer key like any other name; the player's own messages coming back are ignored.
- `/karma debug` reports how the game names the player's character (own character only) and the shape of the target's names.

## 0.19.9

### Fixed
- Sync: on Forever the sender of a channel message arrives as "Name Suffix". The suffix is learnt from the player's
  own messages coming back through the channel, remembered in the settings, and removed from every sender, so
  reviewers are identified by the bare character name like everywhere else in the addon. Own messages are no longer
  counted as received, and senders with an unknown decoration are ignored instead of being stored under a wrong name.

## 0.19.8

### Changed
- `/karma debug` shows what surrounds the player's own name in the sender of channel messages (text and byte values, never other players' names).

## 0.19.7

### Fixed
- The `.toc` no longer loads `Libs\embeds.xml` while `Libs/` is empty: the game reported four "Couldn't open / Error loading" warnings at login.
  Uncomment the line when the libraries are embedded (see README).

## 0.19.6

### Changed
- Sync: own messages are also recognised ignoring letter case.
- `/karma debug` describes the first message from a different sender (name length, case, message kind; never the name)
  to help find why received messages equal sent ones when nobody else has the addon.

## 0.19.5

### Added
- Shift-click on the minimap button opens the debug report.
- The debug window closes by itself after the report is copied with Ctrl+C.

## 0.19.4

### Fixed
- Sync: messages sent by the player's own character that come back through the channel are now ignored by name as well,
  so they no longer count as messages received from others.
- `/karma debug` shows how many own messages were ignored and the shape of the sender names seen.

## 0.19.3

### Changed
- Group Finder: the Classic-based clients use `LFGBrowseSearchEntry_Update` for the rows of the group list; it is now hooked too.
- `/karma debug` shows which Group Finder functions were hooked, the field names of the first rows and results seen,
  and the full list of Group Finder functions, to find the right names for the applicant list.

## 0.19.2

### Fixed
- **Account token was never produced in the real game.** The SHA-256 code relied on bit functions (`ror`, `tobit`, `tohex`)
  that the game's `bit` library does not have, so the token was empty and the one-voice-per-account rule had no effect on
  shared reports. SHA-256 is now plain arithmetic (no library), checked against 48 reference values on Lua 5.1 and 5.3,
  with a self-test at load. Tokens are cached per target.

### Added
- `/karma debug` and `/karma lfg status` list the Group Finder related globals the client really has (functions, mixins, frames),
  and retry the Group Finder hooks, to find the right names.

## 0.19.1

### Fixed
- Long texts in the early development notice, the reminder, the debug window, the footer hint and the recent players
  view were cut off with "..." instead of wrapping onto several lines.

## 0.19.0

### Added
- **`/karma debug`**: a window with a text report to copy into bug reports (versions, ruleset, settings, sync counters,
  data counters, Group Finder status, last errors). It contains no names, notes or account secrets.
- **Login sync.** Once the hidden channel is joined, the addon asks the other users about you, your guild, your group
  and the players you played with lately (up to 30 targets, spread over time). `/karma sync now` repeats it.
  Opening your own karma also asks for updates.
- **Early development notice** at login, with a check box that hides it until the next version.

## 0.18.2

### Changed
- Scores and per-report values are no longer rounded: up to two decimals are shown (for example 996.25 or +3.75),
  without trailing zeros. The warning threshold is still compared with the exact value.
- History rows no longer show the weight of a report (only *Expired* when it no longer counts).
- The reminder message says that it can be turned off in the options.

## 0.18.0

### Added
- **Shared play check.** A new report about a player needs to have been in a group with them in the last 14 days,
  however briefly (an enchant or a scam can take a moment).
  A guild can be rated by its members or by someone who recently played with one of its members. The addon tracks
  who is in your group while you play. Editing or removing the report you just made never needs it.
- **Recent players** view (button in the window, `/karma recent`): the players you played with, with time together and
  a *Rated* mark. Click one to rate them.
- **Reminder.** When an activity ends (you leave a group or an instance, a dungeon, Mythic+ or battleground finishes) a small
  message offers to rate the people you were with. It never appears in combat, shows each group once and can be
  switched off in the options or with `/karma remind off`. It only offers players you spent at least 5 minutes with;
  shorter contacts can still be rated from *Recent players*.
- **Decay.** A report counts fully for 3 months, half from 3 to 6 months, a quarter from 6 to 12 months and not at all
  after that (months are 30 days). History rows show the weight or *Expired*. Reports older than 12 months are not
  accepted from other users and are deleted locally after about 13 months.

### Notes
- The shared play rule is checked on your own client only: other users can't verify it, so a modified client can skip it.
- The 14 days are fixed in the code, like the level limit.

## 0.17.1

### Changed
- The warning threshold box now sits under the "warn me" check box and is greyed out and inactive while warnings are off.
- The right-click menu on a portrait has one entry, **Karma of Warcraft**, with a submenu: *Rate character* and
  *Rate guild* (disabled when the player's guild isn't known).

## 0.17.0

### Added
- **Language setting.** *Automatic* (the game client's language), English or Italiano; also `/karma language`.
  Changing it redraws the window at once. Translation files now only register a table (`ns.Locales`), so a new language
  is a new file plus one line in `ns.LANGUAGES`. Category names follow the language too.
- **Warning threshold as a number box.** Type any whole number from 0 to 1000; it is checked when you press Enter or
  leave the box, and an invalid entry goes back to the current value with a message. `/karma threshold` uses the same check.

### Changed
- The karma window is larger (860x580) and shows up to 8 reports in the history.
- On/Off buttons in the options are now check boxes.
- The theme is called "Forever" (without "(native)"); previews are bigger.

## 0.16.0

### Changed
- **Options moved into the karma window.** The *Options* button swaps the report panels for the options view
  (*Back* returns). The game's options menu (AddOns) now only holds a button that opens it.
- **Minimap button:** right-click opens (or closes) the options. Left-click is unchanged.
- **Theme picker with previews:** each theme is shown as a miniature of the window; click one to apply it.
- The warning threshold uses -/+ buttons (steps of 10, 500-1000) instead of a Blizzard slider.

## 0.15.0

### Added
- **Options page** (since 0.16.0 inside the karma window, see above). It holds: window theme, minimap button, sharing, notes from other users, group warnings,
  warning threshold and Group Finder karma. Every setting still has its slash command.

### Changed
- The theme button of the karma window is replaced by the *Options* button; the theme is chosen in the options page
  (`/karma theme` still works).

## 0.14.0

### Added (experimental)
- **Group Finder.** A small karma value next to every applicant (group leader view) and next to the leader of each
  group in the search results. Unknown players show a grey dash until a report arrives. It hooks the Blizzard update
  functions without replacing them and skips any name that is missing or hidden (secret).
- `/karma lfg [on|off|status]`: toggle, and a diagnostic that shows which APIs and hooks were found.

### Notes
- Written without access to the Forever Group Finder frames: function names, anchors and name availability still
  have to be confirmed in game.

## 0.13.0

### Added
- **Alt protection.** The addon remembers which characters of your account it has seen (SavedVariables are account-wide).
  Your characters can't review each other, and only one of them can report a given player or guild.
- **Per-target account token.** Every shared report carries 8 hex characters of `SHA-256(accountSecret|target)`
  as its last field. Receivers keep one report per token and target. Tokens for different targets can't be linked
  to each other; the secret never leaves your SavedVariables. Older clients ignore the extra field.
- `Hash.lua`: pure-Lua SHA-256 (checked against Python `hashlib` on 51 test vectors).

### Limits
- The token is self-declared: a modified client can omit or forge it.
- Alts that were never logged in with the addon, or belong to a different account, can't be detected.
- If a character is renamed or transferred, its old reports may look like another character's.

## 0.12.0
- **Guild karma.** Guilds can be reported like players (same rules: level 60 reviewers only, one new report per hour per guild, edits and removal inside that hour, same note limit and filter). Guild categories: Well organized, Friendly and welcoming, Fair loot rules, Constant drama, Toxic community, Abusive leadership, Unfair loot rules, Scam. A guild is identified as `Guild Name#ruleset`.
- **Two karma values for everyone.** Players and guilds now show a total karma and a second value that leaves out the reports written by members of the same guild (for a guild: by its own members). Members' reports have the same weight in the total.
- The guild line of a player is a link to the guild's page; the tooltip shows the guild's karma; `/karma guild [name]` and the search bar also find guilds.
- Sync: new message kinds `GR`, `GD`, `GQ` for guild reports (same protocol version; older clients ignore them). Only guilds of your own ruleset are accepted, and a report's category must match its kind (player or guild).

## 0.11.2
- Identity model for Forever (realmless, one ruleset per character): player keys stay the character's full name (unique across rulesets); guilds are identified as `Guild Name#ruleset`. The same-guild hash now includes the ruleset, so equal guild names in different rulesets never match. Reports flagged "same guild" by older versions lose the flag (it is cosmetic).
- `/karma sync` also prints the detected ruleset.

## 0.11.1
- The minimap button is now registered through LibDataBroker-1.1 and LibDBIcon-1.0 (the standard way, so minimap managers can find it). If the libraries are not installed the addon falls back to its own button. `/karma minimap` also reports which one is in use.

## 0.11.0
- Offensive words in notes are replaced by asterisks (`Censor.lua`), English and Italian lists. Whole-word matching with a stem syntax, so innocent words ("class", "assassin") are untouched; handles upper case, leetspeak and stretched letters. Applied before sending and again when displaying, so notes from older or modified clients are filtered too.

## 0.10.0
- Notes now travel with the reports, limited to 50 characters. They are stripped of control characters and chat formatting by both sender and receiver. `/karma notes on|off` shows or hides notes written by other users.
- Reports written by someone from the same guild as the reported player are flagged ("Same guild") in the history, in the tooltip and in the window summary. It is a transparency flag only: the score is not changed. Only a short hash of the guild name is sent.
- Sharing protocol bumped to v2 (v1 clients are ignored).

## 0.9.0
- Sharing between users through a hidden chat channel (`KoWSync`), protocol v1. Only first-hand reports are accepted (the reviewer is the message sender); notes are never sent.
- Receiver-side validation: reviewer level, one new report per reviewer per player per hour, edits only inside that hour, clock-skew checks, per-sender rate and storage limits.
- Players are queried on demand (tooltip, window, group members); reviewers answer for the reports they wrote themselves.
- `/karma sync [on|off]` to check status or turn sharing off.

## 0.8.0
- Window themes: `modern-gold` (default), `modern-dark` and `forever` (native Warcraft frames). Switch with the button in the window or `/karma theme <name>`.
- The window is now built from a per-theme skin (`Theme.lua`).

## 0.7.2
- Custom logo and minimap icon.

## 0.7.1
- The minimum reviewer level is now a private, hardcoded constant.

## 0.7.0
- Minimap button (click: open your karma, drag: move). `/karma minimap` shows or hides it.
- Player search bar. Players exist in the database from their first report; otherwise "Not found".
- Only level 60 characters can leave reports.
- `/karma` with no arguments opens the window; help moved to `/karma help`.

## 0.6.0
- New window: player summary (name, class, guild, karma), report history and a "new report" panel.
- Class, level and guild are cached while a unit is available.

## 0.5.0
- Anti-spam: one new report per player per hour; during that hour the report can only be edited or removed.

## 0.4.0
- Karma starts at 1000 and each category has a weight (from +15 to -100).
- Scores are computed from the category weights, so changing the scale applies retroactively.

## 0.3.0
- Localization system. English is the default language; Italian (`itIT`) included.

## 0.2.0
- Renamed to **Karma of Warcraft** and split into modules.

## 0.1.0
- First local-only version: reports, tooltip line, group warning.
