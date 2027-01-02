# Changelog

## 0.41.0

### Changed
- **Four good and four bad categories** for players and for guilds: before there were three good and six bad ones (and three
  and five for the guilds), which pushed towards the negative reports. *AFK / inactive* and *Leaves the group* are now one
  category, *AFK / leaves the group* (-25); *Ninja looting* and *Scam* are one, *Ninja looting / scam* (-100); the guilds'
  *Unfair loot rules* and *Scam (gold / loot)* are one, *Scam / unfair loot rules* (-100). New: *Team player* (+10) for
  players and *Helps new players* (+10) for guilds. The window of the quick rating shows the good ones on the left and the bad
  ones on the right. Reports already saved or received with the old names count as the merged category. A report of the
  merged category now costs what the heavier of the two cost, so a ninja report is -100 instead of -75.

### Added
- **Blacklist: guilds.** Write a guild between braces, `{Guild Name}`, on a line of the blacklist (with the source like for a player; they are shared in offers too). You get the warning "<name> is a member of a blacklisted guild" as soon as the addon knows the guild of a member of your group, even after he joined. Guilds are not put on the game's ignore list and are not shown in Group Finder yet. The page of a player and of a guild has an *Add to blacklist* button (and the right-click menu of a player has one for his guild). The submenu of the right-click menu is now titled with the icon of the addon and the word *Karma*, and the tooltip shows "Karma: Blacklist" (and "Guild karma: Blacklist").
- **Offer your blacklist.** In the Blacklist page (and in the right-click menu of a player) you can offer your list to one
  player, your group, your raid or your guild. It is never automatic, on either side: the one who receives it sees a window
  "<name> wants to share their blacklist with you" (with how many names, and how many are new to him) and accepts or
  declines. The names he accepts are added at the end of his own list, marked with the sender as its source; the ones he
  already has are left alone. Nothing is added before he answers.
- **The source of every name.** A line of the blacklist is now `Name Surname-Source`: the player who shared the name with you,
  you (names you add yourself, from the menu of a player or by hand), or `Discord Community Server` (the public list). The
  source is shown in the tooltip and in the player window: "Blacklist (Source)". When you save the text by hand, a new line
  without a source gets your own character name, and a source that is neither one of your characters nor
  `Discord Community Server` is replaced by your name, with a window that says why: nobody can make a list or a name look as
  if it came from somebody else. Lines that were already saved keep what they had (older lines without a source stay without
  one). Names that arrive through an offer always get the sender as the source.
- **The offer carries the source.** Every name travels with where it came from in the first place (Discord Community Server, or the
  character that first listed it; nothing when it was the sender himself). The receiver writes `Name Surname-Sender, via Origin`:
  the sender is always the one who vouches, the origin is what he says about it. An origin that does not look like a character
  name is dropped. Offers are version 2 of the message format (`KoWB`): the first test builds of 0.41.0 do not understand them.
  Up to 300 names in an offer.
- An option, *Let others offer me their blacklist* (on by default, it is only an offer), turns the windows off.
- Safeguards on the receiving side: no window from yourself, from somebody on your own blacklist or ignored in the game, or
  when nothing in the offer is new; at most 3 offers wait for an answer; after a decline the same player is quiet for 10
  minutes; the window waits for the end of a fight; names are checked like the lines of the list (no escape codes, no
  comments, a surname is needed). Up to 300 names in an offer, 20 seconds between two offers.
- It uses its own addon prefix (`KoWB`), apart from the reports of the sync. The debug report counts offers and answers.

### Fixed
- **Recent players by activity:** in dungeons and raids the rated players stay, marked "Rated: ...", until everybody in that activity is rated, so you can see how the group was made; then the whole activity goes. Trades and the other activities let a player go as soon as he is rated.
- *Also ignore them in the game*: the game updates the size of its ignore list only after a moment, so five names added in
  one step could go over the 50 places. The count now includes the names just sent.
- The warning for a listed player in the group is no longer hidden by a karma warning that came first for the same player
  (for example when you add him to the blacklist while he is already in the group).
- The window of a shared blacklist is also shown when you are dead (before, the offer was refused for you and the sender was
  muted for 10 minutes).
- The Blacklist page: the help text and the offer area no longer overlap the controls next to them.
- Loading the saved data: a damaged piece of data (the language, the cleanup of old data, the data steps) no longer stops the
  rest of the addon from loading; the error goes to the debug report instead.
- Sharing: a message that the game refused once could never be retried again in the same session if the same text came
  up later; it gets its retry again after it was sent.

## 0.40.0

### Added
- **Blacklist** (options, new category): the people you do not want to play with, one name per line ("Name Surname"), in one
  text. A line that starts with `#` is a comment; a comment with a date (`# Last update: 2026-12-31`) is shown under the
  text as the date of the last update. The text stays on this computer: never sent, removed by *Delete my data*. A list
  published by a community can be pasted as it is.
- The Blacklist box: a click anywhere in it (also when it is empty) puts the cursor at the end of the text.
- Right-click on a player (menu "Karma of Warcraft"): **Add to blacklist**, or **Remove from blacklist** when he is listed.
- A listed player is shown as **Blacklist** (red) instead of the karma everywhere the karma would be shown: tooltip, player
  window, recent players (and the group average), search, Group Finder (a group with a listed member shows "Avg Blacklist"),
  `/karma info`. The karma and the reports are not changed and nothing is stored about the player.
- A warning when a listed player is in your group, once, whatever the karma warning setting: a chat line, a sound and a big
  message in the middle of the screen (red band, "BLACKLIST", the names; several players who join together share one message;
  it stays 7 seconds, a click closes it).
- Option **Also ignore them in the game** (off by default): the listed players are put on the ignore list of the game and
  taken off when they leave the list (name removed, list emptied, option turned off, data deleted). Only the names that the
  addon added are ever taken off; what you ignored by hand stays. Names go in small steps; when the list of the game is
  full (50 places) the rest is skipped and a chat line says how many.
- A listed character that was renamed is still recognized through the game's own identifier kept on this computer.
- The options page says where to find lists of players known for bad behaviour: the word Discord opens the links page.

## 0.39.1

### Changed
- **The search results scroll** too (mouse wheel and bar), like the recent players: no more pages. A new search starts
  at the top.

### Cleaned up
- **One scrolling area for everything.** The options, the recent players and the search use the same code now
  (`Scroll.lua`): wheel, bar that can be dragged, position kept inside the content. The copy that was in the options is
  gone.
- The rows of the list by activity are one list (`Runs.Items`): the pages and the repeated heading *(continued)* are
  gone, with the strings *Previous*, *Next*, *Page %d of %d* and *continued* in the four translations (424
  strings per language remain).
- The tests cover the scrolling of the three lists.

## 0.39.0

### Changed
- **The recent players list scrolls instead of being divided in pages.** Mouse wheel and a bar on the right, like the
  options; no more *Previous* / *Next*. It works for the three tabs (Recent, Just rated, My group) and for the two views
  (by activity and by player). The list keeps its place when it is refreshed (for example after a rating) and goes back
  to the top when you change tab or view. Only the rows in view exist and they are reused, so a long list costs the
  same as a short one. The rows are a little narrower (796 instead of 810 pixels) to leave room for the bar.
- The search results are still divided in pages.

## 0.38.2

### Fixed
- **False "renamed character" notices in raids.** When a player joins a group, the game gives the name "Unknown" for a
  moment, until the data arrives. The addon took it for a name, and when the real one came it announced "X is the same
  character as Unknown". Now a unit without a name has no key at all (this also stops the "Unknown" player from being
  recorded as someone you played with, in the recent activities and in the profiles), and a name without a surname is
  never used to follow a character. What 0.38.0 and 0.38.1 had stored with that name (identifiers, renames, the fake
  played-with entry, the fake activity member) is cleaned once, at the first login.
- The play time that those false renames had carried to real players is not taken back (it was a few minutes each).

### Changed
- **The players played with are remembered up to 1500** (was 500). A raid of 40 filled the old limit in a few nights and
  the oldest players, still inside the 14 days in which they can be rated, were dropped.

## 0.38.1

### Changed
- **Everybody is asked again for the consent.** The text of the sharing window was incomplete before 0.38.0 (it did
  not mention the requests with the names you look up), so an answer given to it is not an answer to the new text.
  At the first login with this version the window comes back, the chat explains why, and **nothing is shared or
  received until you answer** (also for those who had said no). From now on the consent has a version number: it is
  asked again only when the text changes because of what is sent.
- `/karma sync on` and the option *Share reports with other users*, when there is no answer yet, open the window
  instead of accepting without showing the text.

## 0.38.0

### Changed
- **The consent window now says everything that is sent.** Besides your reports, the addon sends *requests* that ask
  the other users for the reports about a name (when you look at a player, join a group or open a window), so they can
  see which names you looked up. The window said "nothing else": it was incomplete. The text is longer, the window
  taller, and the four translations are rewritten. Whoever accepted before keeps the answer; `/karma debug consent`
  shows the window again.
- **The identifiers of the characters are kept for good.** They are what lets the addon follow a character through a
  rename, so nothing expires (only a safety limit of 20000, so that the saved file cannot grow without end). *Delete my
  data* still removes them. Every identifier now remembers all the names it was seen with.
- **The window that asks for the debug report is periodic, not tied to a rename.** At most once every three days (the
  first one a day after the first start), at a quiet moment, to collect as much data as possible. It can still be turned
  off with *Don't ask again* or in the options.

### Added
- **Your own reports follow your character through a rename.** The addon ties the character to its identifier (on
  your computer only). After a rename, the reports you wrote with the old name are still recognised as yours: they are
  marked in the history, counted in `/karma data`, shown in the tooltip and in the recent players, and the player
  page says "You already reported X with your previous name Y". They cannot be edited or withdrawn with the new name
  (the other users know them under the old one), and they are not sent again.
- The debug report says how many of your reports are under a former name and how many names are known for your
  character.

## 0.37.0

### Added
- **Renamed characters are recognised, on your computer only.** The game has an identifier for each character that does
  not change with the name. The addon now remembers, locally, which identifier went with which name for the players you
  meet (groups, trades, tooltips, targets). If the same identifier appears with another name, the chat says so, the
  player page shows *Formerly X* (and the old name's page shows *Now Y*), and the time you played with the old name is
  carried over to the new one, so you can still rate the person you played with. The shared reports are not touched:
  they stay with the name they were written for. Nothing about this is sent. If a name is taken by somebody else, the
  note is dropped. Identifiers are forgotten after 90 days without seeing the player (at most 1500).
- **A window that asks you to send the debug report** (beta only). At most once a week, at a quiet moment (not in
  combat, in a group or in an instance), and sooner when a rename is noticed. It only opens the report page; nothing is
  sent by the addon. *Don't ask again* in the window, or the new option in General, turns it off.
- **Debug report**: what the game gave for the identifier of each kind of unit (readable, hidden, missing; self, group,
  trade, looked at), the shape of the identifier (never its value), the renames and name changes noticed, and the state
  of the request window.
- `/karma data` shows how many identifiers and renames are stored; *Delete my data* removes them.

### Changed
- Docs: `docs/PRIVACY.md` and `docs/FAQ.md` describe the identifiers and the window.

## 0.36.0

### Fixed
- **A raid of 40 made every incoming report expensive.** Each report that arrived while you were in a group, and each
  roster event, checked the whole group again (every member and their score). The check is now asked for many times
  but runs once, a second after the first request: 1600 reports from 40 users cost 23 ms instead of 680 ms in the
  simulation. The measurements and the method are in `docs/PERFORMANCE.md`; the script is `tests/perf_raid.lua`.

### Added
- **The protocol is written down** (`docs/PROTOCOL.md`): every message with its fields, the limits, the rules for
  changing it (additions only, tolerant receivers, stable category ids, fixed channel), the support window (two
  release versions) and the plan for the freeze at 1.0.0.
- **Categories this version does not know are stored, not counted.** A report with a category added by a newer version
  is kept (if the id is well formed) and does not change any score or list; it counts as soon as the addon is updated.
  Before, it was dropped.
- **The limit of stored reports per sender is 1000 (was 300) and the oldest is replaced.** Before, at the limit the new
  reports of that sender were refused, so a very active reviewer disappeared exactly when they were most active. Now
  the oldest report of that sender is replaced by the new one; the chat says it once per session and asks to report it
  on Discord with the debug report, so that we can review the limit. The debug report counts the replacements.
- The tests are in the repository (`tests/harness.lua`, run from `tests` with `texlua harness.lua`; also
  `RESTORED=1 texlua harness.lua`).
- Tests with the messages of every version out there ("golden messages") that every new version must read.

## 0.35.1

### Fixed
- **Trades: one row per player.** Every trade window with the same player made a new row in the *Trades* section. Now
  a player is listed once, however many trades you make with them; more trades only refresh the row (time and place) and the place shows how many: *Trade in Ironforge (x4)*.
  A new row is made again only after the same time that has to pass before a rated player is offered again (1 day,
  7 days for your guild). Rows made by the older version are shown once too, and the "x" hides all of them.

## 0.35.0

### Added
- **A notice in the chat when a newer version is available.** The addon cannot look at CurseForge, so the users tell
  each other: with sharing on, each client sends its version number (message `3;V;<version>`, at the login sync and
  every two hours). When two different users report a newer version, the chat says so once, and again at the next
  login until you update. A made-up number is limited: it must be well formed, at most one major version ahead and
  come from two users. Older clients ignore the message. The debug report shows what was seen.

## 0.34.0

### Added
- **Pseudonyms for reviewers.** In the history of a player, each report written by somebody else shows the reviewer as
  a classic creature and four digits (`Murloc#0014`, `Gnoll#7302`...) and their karma rounded to the nearest hundred
  (`~1200`). The pseudonym is made on your computer from your own secret: nobody else sees the same one for the same
  person, and no name can be recovered from it. The karma is rounded on purpose, so that it does not point to a person.
- **What a player tends to write.** On the page of a player: *Tends to leave reports: Positive (9/10)* or *Negative*,
  counting the reports of that kind out of all the reports of that player that you have received; a tie counts as
  positive. It does not change when you ignore somebody.
- **Ignore a reviewer.** A button on each report of somebody else (click twice). Their reports are hidden and left out
  of every score you see; the page says how many are hidden. The options have a new page, *Ignored reviewers*, with
  the list by pseudonym and *Stop ignoring*. Ignoring works on the pseudonym, never on a name, so it cannot be used to
  find out who wrote a report. Everything stays on your computer.
- *Delete my data* also forgets the pseudonyms and the ignored reviewers.

## 0.33.0

### Added
- **The saved data has a format number** (`Data.lua`), with a list of steps that bring older data to the current one.
  The old "threshold reset" is now step 1. If the data comes from a newer version of the addon (after going back to an
  older one), it is left untouched and the chat says so; a step that fails is reported and does not advance the number.
  The debug report shows the format.
- **Delete my data.** `/karma data` shows what is stored (reports, players played with, activities, trades).
  `/karma data delete`, or the button *Delete my data...* in the general options, asks first and then withdraws your
  reports from the other users (while sharing is on) and clears everything the addon saved: reports, received reports,
  players played with, activities, trades, profiles, your list of characters and the secret that ties your reports.
  The settings stay. Others receive the withdrawal only if they are online.

## 0.32.0

### Added
- **The recent players divided by activity.** In the *Recent* tab the list is now divided into sections, newest first:
  one for each dungeon, raid, battleground, arena or group of the open world, then the trades, then *Other players*
  (met before activities were recorded, or in a short group outside instances). Each section has a heading with the
  place, the day and time and the number of players, and can be collapsed (the button on the left) or closed (the
  "x" on the right, on every section). A big raid shows the first players and "N more players" (click to show them);
  a page that starts inside a section repeats its heading.
- **One rating per player.** A player who was in several activities appears in each one, but once rated, every place
  shows what you gave (and when) instead of the buttons; a rating old enough to be asked again shows the buttons again,
  as before. The "x" of a player's row hides him only in that activity; "Clear the list" hides everybody who is listed, the players you already rated included.
- **A switch, *By run* / *By player***, next to *Clear the list*: *By player* is the flat list that was there before.
  The choice is remembered.
- The buttons at the top of the *Recent* tab take the width of their text, so nothing is cut in other languages
  or when the numbers between brackets grow.
- **Links and reports** is now a category of the options, below the experimental options, instead of a separate
  window (`/karma report` and Shift-click on the minimap button open it). It does not close by itself any more.
  New button **Reload the interface** (same as `/reload`); the three buttons are above the text of the debug report.
- **Raids:** an expired lockout (the game keeps it in the list, with the same number, until you enter again) is no
  longer used to tell raids apart.
- A first draft of the plan to 1.0.0 is in `docs/ROADMAP-1.0.md`.

## 0.31.1

### Changed
- **Longer notes: up to 190 characters** (before: 50), to say in a few words what happened. The report message keeps
  the first 50 characters, as before; when the note is longer, a second message follows with the whole text and the
  receivers join it to the report (same sender, player and times). Versions before 0.31.1 ignore the second message
  and show the first 50 characters; if it is lost, the first 50 remain. In the history of a player the note is cut
  to one line and shown whole when the mouse is over the row. Languages that use more than one byte per letter
  (Russian, for example) get a shorter note to the others, because a message holds 255 bytes. The consent text
  was updated for the new length.

## 0.31.0

### Added
- **The addon now keeps the activities you played** (dungeons, raids, battlegrounds and arenas, groups of the open
  world) and the trades, locally, for 14 days. Nothing is shown yet: it is the base of the coming list of recent
  players divided by activity. Nothing about it is shared with anybody. Rules, from tests on this client:
  - A visit to an instance is the same run as the last one if you come back within 10 minutes, no reset of the
    instance was announced by the game, and no fewer bosses are dead than before. For raids the game's own saved
    instance (lockout id) decides, whatever the time.
  - If you were inside for more than 15 minutes and come back within 10, a small window asks whether it is the same
    run (an instance can be reset in a few seconds by leaving it). No answer counts as the same run.
  - A battleground or arena is always a separate run.
  - A group of the open world is a run only if it lasts 10 minutes and never entered an instance: the part outside of
    a group that then goes inside is not kept.
- **More in `/karma report`** (for the tests, no player names): the stored runs, the places you went through, the saved
  instances, the message of a manual reset of the instances, the members whose name can be read inside instances, and
  a timeline of what happens to the sharing channel.

### Fixed
- **Sharing during loading screens.** The game refuses addon messages while it loads (seen as a general error when
  entering an instance), and the message was lost. Now sending waits for the loading screen to end, and a message
  refused with that error is tried once more.

## 0.30.1

### Added
- **New category: Ignores mechanics (-20).** For players who ignore or refuse the mechanics or the instructions of
  the fight on purpose, as opposed to *Skilled player* on the positive side. It is milder than leaving the group (-25)
  and heavier than being AFK (-15); its tooltip says that it is not for those who are just not good at it. It is in
  the rating window, the quick rating and the recent players tab (short name *Mechanics*), and in the translations.
  Users on an older version do not know this category and ignore reports that use it, until they update.

### Fixed
- **Group Finder: wrong or missing karma lines.** In some lists the game hides the size of a group; the comparison
  failed with an error and the row kept the text of the group shown there before ("Karma Unknown" on a group, no line
  on others). Now the row is cleared first, and when the size is hidden it stays empty instead of showing a wrong line.

### Changed
- **A guild cannot raise its own karma.** The positive reports written by members of a guild about their own guild are
  still listed in its history (marked *Member, not counted*, with 0 points) but do not count: not in the karma, not as
  witnesses of an episode, not for the number of reports. The negative reports of members do count, because a member is
  often the best witness of a guild with abusive leaders or unfair loot rules. This takes away the reason to ask
  the members to rate the guild well. Players are not affected: reports of guildmates still count and are flagged.
  The guild is the one the reviewer declares in the report, like everything else sent by a user (see the notes on
  what a modified client can do).

## 0.30.0

### Changed
- **The karma counts events, not witnesses.** Before, every report was a separate offence: one ninja looting seen by
  the 9 other people of a raid cost 675 points (1000 became 325), and by 19 people it zeroed the player. Now reports
  about the same target and the same category written within 24 hours of the first one are one *episode*: it counts
  once, plus a quarter of its weight for every other witness, up to twice the weight (the ninja looting in the raid
  costs 150 points, whatever the number of witnesses). Episodes on different days add up in full, so repeating a
  behaviour keeps costing points, and nobody is zeroed by a single evening. The same rule is used for positive
  reports, for guilds and when reports age. The new numbers are the same for every user on this version.
- In the history of a player, the number on each row is its part of the episode, so the rows add up to the score.
- The explanations of the categories and the welcome guide describe the new rule.

### Faster
- Searching for a player or a guild by name no longer computes the score of every player in the database (60 times
  faster with 1500 players).
- The score is computed with less work: the guild of the target is worked out once instead of once per report, and
  guild hashes are remembered.
- The most reported category no longer depends on the order the game lists the reports in.

## 0.29.3

### Removed
- `/karma debug` and `/karma links`: `/karma report` is the only command. (`/karma debug consent` stays as a test command.)

### Changed
- The debug report has a *Festival theme* line: automatic change on or off, state, festival found, chosen theme, theme in
  use and remembered periods. It helps to find problems with the seasonal themes.
- **The debug report has no character names.** The *Identity* line used to show your own character's name; it now
  shows only the shape of the names (length, space, hyphen, capital), which is what is needed to find naming problems.
  There is nothing to hide before pasting the report.
- **One window for reports and the debug report.** `/karma report` (and Shift-click on the minimap
  button) opens the window, with nothing selected: the addresses on top, each with a **Copy** button, and the debug report below. *Copy*
  selects that text only (anything selected before is deselected) and asks to press Ctrl+C (the game does not let an addon write to the clipboard). The window stays
  open after an address is copied and closes by itself, after a moment, only when the debug report is copied. The
  window tells this beforehand and after the copy, so that the closing is not taken for an error.
- **Links and reports.** The *Report a problem* window is now *Links and reports* (`/karma report`):
  it lists the addresses to copy, one per row, for Discord (reports, suggestions, translations), GitHub issues and the
  CurseForge page. A row with no address is not shown. The texts follow a language change.
- The welcome notice now points to `/karma report`. When the addon catches an error or a sharing problem, the chat
  line is followed by a hint to report it on Discord (`/karma report` shows the link). Discord invite added.
- GitHub: a bug report form (`.github/ISSUE_TEMPLATE/bug_report.yml`) asks for version, what happened, how to repeat
  it, the debug report and any Lua errors.

## 0.29.2

### Changed
- The *Darkmoon Faire* and *Hallow's End* themes looked almost the same. *Darkmoon Faire* is now light violet with
  fairground green; *Hallow's End* is deep purple-black with pumpkin orange.

## 0.29.1

### Fixed
- **Festival theme not loaded until the calendar was opened by hand.** After the login the game sometimes still shows
  a calendar that makes no sense (the year 2004). The addon now asks for the calendar again a few times (5, 15 and 40
  seconds after the start, then every 5 minutes while it is not ready) and, if the calendar is still on a wrong month,
  moves it to the current month, like the calendar window does when it opens.
- **The theme went back to the chosen one when the calendar was browsed.** The addon read "today" from the month that
  the calendar was showing, and a month that is far away is not loaded by the game, so it looked like "no festival".
  Today is now read live only when the shown month is the current one or next to it.
- The dates of the festivals seen in the calendar (any month you look at, and the current one) are remembered in the
  saved variables. Today's festival is found from them, so it is known right after the login, before the calendar
  answers, and it does not change while you browse the calendar. A festival is forgotten once it is over.
- `/karma calendar` also shows the state of the festival theme (option, state, theme, remembered periods).

## 0.29.0

### Added
- **Six new festival themes**: *Lunar Festival* (deep red and gold), *Love is in the Air* (pink), *Noblegarden* (spring
  pastels), *Midsummer* (fire orange), *Harvest Festival* (autumn gold and brown) and *Hallow's End* (near-black with
  pumpkin orange, purple and slime green). With *Christmas* and *Darkmoon Faire* there are now eight festival themes
  next to the three base ones.
- **The window can follow the game's festivals by itself.** New option *Change theme with the in-game festivals*
  (options, Theme page), **off by default**. When the game calendar lists a festival for today, the window wears its
  theme; when it ends, your own choice comes back. Your choice is never overwritten. A line under the option says which
  theme is in use and why.
  - Festivals are recognised by their event ID (so it works in every language), with the English title as a fallback.
    Priority: Love is in the Air, Lunar Festival, Winter Veil, Noblegarden, Midsummer, Harvest Festival, Hallow's End,
    and the Darkmoon Faire (both of its places) last.
  - The calendar is asked to load after the login and read again when the game updates it, every 5 minutes and after
    combat. The month is worked out from the server date, so it does not matter which month the calendar shows. Nothing
    is read in combat and errors from the calendar are ignored. If the data is not ready, nothing changes.
- In the options the three base themes are shown first, then a separator and the festival themes.

### Changed
- The window, the consent window, the notices and the reminder use the *active* theme (the festival's when the option is
  on).

## 0.28.6

### Changed
- `/karma calendar` (test command) now lists each holiday of the month once, with its ID and dates, marks the ones that
  are active today and leaves out the player's own events. Before, it stopped after 25 lines.

## 0.28.5

### Added
- `/karma calendar` (test command, English only): shows in a copyable window whether the game calendar can be read on
  this client (server date, month, events with title and ID). `/karma calendar open` asks the game to load it first.
  Used to decide whether an automatic seasonal theme is possible. It changes nothing.

## 0.28.4

### Fixed
- The tick / cross next to the karma in the player window was not lined up with the number or the word (too big and
  too low, most visible with the word scale on). It now has the size of the text and is centred on its line.

## 0.28.3

### Changed
- **Shorter karma lines in the tooltip.** The text in brackets (number of reports, low confidence, "N from same guild")
  is gone: the grey colour of the number already tells how reliable it is. The line now reads
  `Karma: 1010 | 1000 without guild` (the second number only when members of the same guild have reported the player).
- The most reported category (for example "Skilled player") moves to its own line above the karma line. With the
  experimental word scale on, the word of the scale goes there too ("Average - Skilled player") and the karma line keeps
  the plain number. The guild karma line follows the same layout.
- Other screens and `/karma` commands keep the long format.

## 0.28.2

### Fixed
- **False "Sharing problem" warning in instances.** The game refuses addon messages while they are locked (result 11,
  seen inside an instance). The addon took five refusals in a row for throttling, printed "Sharing problem (messages
  refused, result 11)" in the chat and lost those messages. Now they are kept at the front of the queue, sent again as
  soon as the lock is over (checked every 15 seconds, for about 20 minutes), and the player is not bothered.
- The debug report counts these refusals ("addon messages locked by the game ... kept and retried") and no longer
  prints "ago ago" after the last problem.

## 0.28.1

### Changed
- **Players you already rated are offered again.** Until now anybody you had a report on disappeared from the reminder,
  the Recent list, the quick queue and the minimap badge for good. Now, after you play with them again, they come back
  when your rating is at least **7 days** old for guildmates and **1 day** old for everybody else. Only the time
  together since the rating counts (5 minutes for the reminder, 30 seconds for the list), and a trade made after it
  counts too. The row says "rated N d ago".
- Rating again replaces the old report (still one voice per player) and starts the wait again.

## 0.28.0

### Added
- **Two seasonal themes**: *Christmas* (pine green, cranberry red and gold) and *Darkmoon Faire* (night-sky violet and
  fairground orange). Chosen in the options (Theme), with `/karma theme christmas|darkmoon` or by cycling the theme;
  names translated in all five languages (the French, German and Russian ones are first drafts).
- The theme page of the options shows the five previews in two rows.

### Not done
- Switching theme by itself during the holidays: the game calendar is switched off in WoW Forever, so the dates cannot
  be read. Themes are chosen by hand for now.

## 0.27.0

### Changed
- **Reviewer rules**: the minimum level to leave a report is now **15** (was 60), and you can only rate players
  within **10 levels** of your own. The level of the other player is recorded when you meet (group tick, or the trade
  window) and is not re-read later, so levelling up between the dungeon and the rating does not matter.
  A low-level alt can no longer rate max-level players, and everybody can start building a reputation while levelling.
- Players out of range, or whose level could not be read, stay in the Recent list but have no rating buttons (a short
  reason is shown instead); the dialog says why too, and they are left out of the quick queue and the reminder.
- **Sync protocol v3**: a report now carries the level of the rated player; receivers drop reports whose two levels are
  more than 10 apart. v2 messages are ignored (nobody has a public version yet). Reports saved before this version
  have no target level and are kept locally but not shared.

### Fixed
- The guild of a trade partner was never saved on the "played with" entry.

## 0.26.0

### Changed
- **Options page reorganised**: a menu on the left (General, Theme, Accessibility, Experimental) and a scrolling area
  on the right (mouse wheel, or drag the thin bar), so new options never need smaller text. The chosen category is
  remembered when the window is rebuilt by a theme or language change.
  - General: language, report a problem, minimap button, sharing, notes, warning and threshold, reminder.
  - Theme: the three window themes (previews are a bit smaller to fit).
  - Accessibility: window size (- / + / reset), icons next to scores.
  - Experimental: karma in the Group Finder, words instead of numbers.
- The window size controls moved from the top right of the page to Accessibility.

## 0.25.1

### Fixed
- Word scale: the tooltip (player and guild), the Group Finder rows and the group average still showed a grey dash for
  "nobody has reported this player"; with the word scale on they now show "Unknown". With the option off nothing changes.

## 0.25.0

### Added
- **Word scale (experimental, off by default).** In the options (or `/karma words on|off`): next to the karma number
  a word is shown - Exemplary, Trusted, Good, Average, Doubtful, Risky, Avoid - or "Unknown" for players nobody has
  reported. It applies to tooltips, the karma window (the word is the big text, the number goes under it), the lists,
  the group average, the Group Finder rows and the messages in the chat. The ticks and crosses stay. The score and the
  warning threshold are unchanged; the bands are a first proposal (Average is wide: 980-1019). Few reports (under 3)
  use paler colours as before. In the narrow Group Finder member column the number is kept.
- Words translated in all five languages ("Trusted" is "Fidato" in Italian and "De confiance" in French so it is not
  mistaken for the category "Reliable").

### Changed
- Options page: spacing of the rows is a little tighter to make room for the new option.

## 0.24.4

### Fixed
- The rating reminder came up after a wipe, when you were out of the instance but still in the raid. It now appears
  only when you leave the group (or it disbands): zone changes and the end of a dungeon, raid or battleground no longer
  trigger it, and it never appears while you are in a group. Text of the option updated in all languages.

## 0.24.3

### Added
- **A completed trade counts as having met a player**, like 30 seconds in a group: you can rate them for 14 days.
  Only a trade that both sides accepted and that finished counts (the game's "Trade complete" message); a cancelled
  one does not. Confirmed on Forever with the 0.24.2 probe. In *Recent players* these players show "trade completed";
  the reminder after an activity still only offers people you spent minutes with.

## 0.24.2

### Added
- Trade probe (debug only, changes nothing): `/karma debug` now lists the last trade events and what the game says
  about the other player, to check on Forever whether a completed trade can be recognised.

## 0.24.1

### Changed
- Shared play now needs at least 30 seconds together, also to be allowed to write a new report (before, only the
  list of recent players asked for it). A layer swap, a quick invite or somebody who leaves at once no longer gives
  the right to rate. Hardcoded, not a setting. The message that explains it mentions the 30 seconds.

## 0.24.0

### Added
- **Consent at the first start.** A window explains what is shared and how; until the player answers, nothing is sent
  or received. Closing it without choosing asks again at the next login. The early development notice comes after it.
  Test command (to be removed): `/karma debug consent` shows it again, `/karma debug consent reset` also forgets the
  answer and stops sharing.
- **Movable, scalable window.** The position is saved; a grip in the bottom-right corner (and +/- in the options, and
  `/karma window scale 0.7-1.4`) scales the whole window, so the layouts keep their proportions. `/karma window reset`
  and the options' *Reset* button put it back.
- **My group**: a third tab in *Recent players* (and `/karma group`) with the karma of the other group members,
  lowest first, and the group average.
- All new texts in the five languages. The "Avg" label in the Group Finder is now translated too.

### Changed
- Existing installations are asked for consent once, even if sharing was on before.

## 0.23.4

### Fixed
- Esc did not close the addon window (it opened the game menu instead) after a language change: the rebuilt window
  had the same name as the old one and the game kept pointing to the old, hidden frame. Every window now gets a
  unique name and the old ones are removed from the Esc list.
- Quick-rating buttons in Russian: the Cyrillic fallback font is small and narrow, so it now starts from a larger
  size (it still shrinks only when the row is too narrow).

## 0.23.3

### Fixed
- Quick-rating buttons in Russian: the text was measured with the button's default font (no Cyrillic), so it came out
  too wide and the font was shrunk for nothing. Now the text is measured and drawn with the same font
  (the addon's text font, which has Cyrillic where needed).

## 0.23.2

### Changed
- Quick-rating row: a little wider (towards the "x"), smaller margins and a narrower name column, so the buttons can
  keep a larger font in long languages.

## 0.23.1

### Fixed
- Quick-rating buttons: the labels no longer spill out of the borders in long languages (German, French, Italian).
  Widths are measured on a real button; if the row is too narrow, the font of all the buttons gets smaller
  (down to a minimum) instead of squeezing the buttons. The name column is a little narrower to leave room.

## 0.23.0

### Added
- **French, German and Russian** translations (first drafts, for testing: corrections welcome). Chosen in the options
  or with `/karma language frFR|deDE|ruRU`; "Automatic" follows the client.
- Russian texts use a font with Cyrillic letters when the client is not a Russian one (the standard font of other
  clients has none). Tooltips and chat messages are drawn by the game with its own fonts, so on a non-Russian client
  they may show boxes instead of Cyrillic letters.
- The note filter now also knows common French and German offensive words (Russian is not covered).
- `tools/check_locales.py` checks every language.

## 0.22.2

### Changed
- Quick rating buttons: the width of each button follows its text (and the "Confirm?" text), between a minimum of 44
  and a maximum of 96 pixels, so that any language fits. If they are too wide for the row together, they are
  narrowed in proportion.

## 0.22.1

### Fixed
- The short names of the quick rating buttons stayed in English with the language set to Italian (they were read
  before the language was applied).

## 0.22.0

### Changed
- **Recent players** redone: each row is now name (opens the rating page) | quick rating | x.
  - Quick rating: one button per category (Helpful, Skilled, Reliable, AFK, Leaver, Toxic, Ninja, Scam), one click
    rates the player without a note. A negative category asks for a second click on the same button
    ("Confirm?"). The player then moves to the "Just rated" tab; notes are added from the full rating page.
  - The x hides only that player from the list (they come back if you are grouped with them again).
  - The "Rate them one by one" button is gone from this page. It is still reached from the reminder, from Ctrl+click
    on the minimap button and with `/karma quick`.

## 0.21.1

### Changed
- Search: several characters can share a name (the surname differs), so a search by name now opens a list of all the
  matches (names that start with what you typed, best first) instead of jumping to one of them. A full
  "Name Surname" that matches one character, or a guild, still opens its page directly.

## 0.21.0

### Added
- "Recent players" now has two tabs: **Recent** (grouped with, not rated yet) and **Just rated** (rated in the last
  hour, with the time left to edit or remove the rating). A player you rate moves from the first tab to the second.
- **Clear the list** button (asks to click twice): hides the players in the recent list. They are still counted as
  played with, and come back if you are grouped with them again.

### Changed
- Somebody only appears in the recent players after at least 30 seconds in a group together (layer-swap addons
  group and leave within moments). The first moment in a group no longer counts as time together.

## 0.20.12

### Fixed
- The "Rate players" button of the reminder now rates only the people the reminder is about (the activity that just
  ended). Before it went on with everybody you had played with and not rated yet. The minimap button, the
  "Recent players" page and `/karma quick` still offer everybody.

## 0.20.11

### Fixed
- The karma panel of the window was visually broken once a score had a tick or a cross: the icon inside the large
  number was scaled up and pushed the lines around. In the large numbers the mark is now a separate texture of
  fixed size placed before the number.

## 0.20.10

### Fixed
- A message refused because the channel had just been renumbered (or because of a throttle) is put back at the front
  of the queue once, instead of being lost.

## 0.20.9

### Fixed
- Channel numbering: the server restores our channel at login before General, Trade... exist, so it took a low number
  and pushed them down. Now the channel is moved to the end by swapping it with the next channel one step at a time
  (a few seconds after login and after a zone change), when the client has the swap function, and it is left when
  you log out so there is nothing to restore. `/karma debug` shows whether the move worked.

## 0.20.8

### Added
- Problems with the sharing channel are detected and the player is told (at most once every 30 minutes per kind) to
  report them with `/karma report`: the server refusing or limiting the channel (banned, full, invalid, throttled...),
  failing to join after several tries, messages refused by the client several times in a row, and a very high amount
  of incoming messages (over 600 per minute).
- `/karma debug` shows the notices received from the server about the channel, the last problem, how many sends were
  refused and the peak of incoming messages per minute.

## 0.20.7

### Changed
- Group Finder: the member list of a single player no longer gets a karma column (it is already on the row).

## 0.20.6

### Changed
- Group Finder: a group row shows only the average karma of its members ("Avg"), a single player shows only his own
  karma. `/karma debug` counts the single players and groups seen.

## 0.20.5

### Changed
- Group Finder: the karma of each member is now drawn inside the member list frame (widened as needed), next to the
  level and role icon, instead of in a separate black box.

## 0.20.4

### Added
- Group Finder: hovering a group now shows a small column next to the member list with the karma of each member
  (queries the members that are not known yet, within the usual limits).
- The row of a group shows the average karma of the members that have reports (known/total), once the member list
  has been shown.

### Changed
- `/karma debug` shows what the member list looked like (lines found, member info returned by the client).

## 0.20.3

### Fixed
- The "Report a problem" window (and the debug window) opened behind the main window; they now open on top.
- Group Finder: the karma text is now "Karma -" (or "Karma 1000") on a dark backing, so it is visible on any row.
  `/karma debug` also reports the position and level of the drawn text and lists more Group Finder functions.

## 0.20.2

### Added
- **Reminder on the minimap button**: a red badge shows how many players are waiting to be rated (people you played
  with for at least 5 minutes). The tooltip says so too, and Ctrl+click on the button opens the quick rating.
  The badge follows the "reminders" option.
- **Report a problem** button in the options, and `/karma report`: shows the address of the addon's comments page on
  CurseForge to copy, with a shortcut to the debug report.
- Players who were never reviewed now show "-" in tooltips (player and guild) and in the Group Finder, instead of nothing.

### Changed
- Group Finder: the karma text is drawn on a frame above the row, with a larger font, so other row elements cannot
  cover it. `/karma debug` reports how the first row was drawn.
- Debug window text corrected: the report holds your own character name, not the names of others.

## 0.20.1

### Fixed
- The sharing channel is now joined as a temporary channel. Before, it was a permanent one that the server restored at
  login in the first free slot, pushing General, Trade and the other channels down by one. A permanent membership
  left by an older version is left once and joined again as a temporary one: the numbers of the other channels are
  back to normal from the next login on.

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
