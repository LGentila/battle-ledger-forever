# Saved data format

Battle Ledger Forever saves everything in one table, `BattleLedgerForeverDB`, in the file `WTF\Account\<account>\SavedVariables\BattleLedgerForever.lua`. This document describes version 2 of that table, as written by the add-on 1.0.0. The first test builds (8 and 9 December 2026) wrote version 1: see [Migrations](#migrations).

The add-on only **reads** the data of Honorable Kills Forever (`HonorableKillsForeverDB`) and Rank Points Forever (`RankPointsForeverDB`), after its own `ADDON_LOADED`. It never writes to them.

## Conventions

- **Times** are Unix timestamps (seconds), from `time()`.
- **Durations** are whole seconds.
- **Game day** (`"YYYY-MM-DD"`): the server day, from one daily reset to the next, named after the date that holds its middle (the format of Honorable Kills Forever).
- **Week key**: the time of the weekly reset that **ends** the week, rounded to the hour (the same key as Rank Points Forever, so its weeks can be imported).
- **Character key**: `"Name Surname"`, or `"Name"` for a character without a surname. WoW Forever has no realms since the hotfix of 20 November 2026 (`realm` is `""`). Older keys of Honorable Kills Forever (`"Name-Realm"`, `"Name"`) are imported as they are and merged when the character logs in.
- **Battleground key**: the instance identifier, as a string (`"489"` for Warsong Gulch, `"529"` Arathi Basin, `"2997"` Darkspear Islands, `"30"` Alterac Valley). The list of battlegrounds is never hard-coded: it is read from the game. A battleground never played gets the identifier the built-in values (`Defaults.lua`) know for its name, because the identifier of the game's list may not be the instance's. Imported matches whose battleground is not known yet are kept under `"name:<battleground name>"`, and moved under the instance identifier once that battleground is played.
- **Sets** are strings with `;` between the items (`"calendar;manual"`).
- **Secret values** (values the game hides from add-ons) are never saved. A value that could not be read is simply missing (`nil`), never invented.

## Top level

| Field | Content |
| --- | --- |
| `version` | Version of the format: `2`. Migrations to later versions are in `Core.lua` (`ns.MIGRATIONS`). |
| `created` | When the table was created. |
| `contributorId` | Anonymous identifier of the account in share codes: 8 random characters (`0-9`, `a-z`), drawn once. |
| `settings` | Settings of the account (below). |
| `positions` | Positions of the frames moved by the player (below). |
| `characters` | One record per character of the account (below). |
| `matches` | Recorded matches, oldest first, 5,000 at most (below). |
| `queues` | Finished queues, oldest first, 3,000 at most (below). |
| `weeks` | One record per week, by week key (below). |
| `bgNames` | `[battleground key] = name`, the last name the game gave. Used for matches of a battleground that is no longer in the list. |
| `bgAliases` | `[old key] = new key`, when a battleground first seen in the game's list (its list identifier) turns out to have another instance identifier. |
| `ctaOverride` | Call to Arms set with `/blf cta` or the Summary tab, until the weekly reset: `{ key, name, expires }`, or `{ none = true, expires }` for "no Call to Arms". `nil` when the add-on finds it by itself. |
| `measuresFrom` | Set by "Forget measures" (`/blf forget`): matches recorded before this time are no longer used as measures. The history keeps them. |
| `community` | Values imported from share codes (below). |
| `imports` | What was taken from Honorable Kills Forever and Rank Points Forever (below). |
| `charIds`, `nextCharId` | `[character key] = number`: a stable number per character, used instead of the name in the CSV export. |
| `diag` | Data for `/blf check`: `log` (the internal log, 200 lines at most, without any character name), `pos`, and the fields last read on the scoreboard (`scoreFields`). |

## `settings`

Default values are filled in at each login (as `ApplyDefaults` in Honorable Kills Forever), so settings added later need no migration.

| Field | Default | Meaning |
| --- | --- | --- |
| `minimap.shown` | `true` | Minimap button shown. |
| `minimap.angle` | `200` | Position of the minimap button around the minimap, in degrees. |
| `pvpButton.shown` | `true` | Button under the tabs of the character window shown. |
| `pvpButton.frame` | none | Frame chosen with `/blf attach <FrameName>` (the panel and the button go on it); `nil` for automatic detection. |
| `window.tab` | `"summary"` | Last tab opened: `"summary"`, `"statistics"` or `"characters"`. |
| `window.welcomeDismissed` | `false` | The welcome text of the Summary tab was closed. |
| `window.withPvP` | `true` | The panel opens with the PvP tab of the character window. Set to `false` when the player closes the panel there by hand, and back to `true` when they open it there (or with the option). |
| `counter.shown` | `false` | On-screen counter shown. |
| `counter.locked` | `false` | Counter locked (cannot move, lets the clicks through). |
| `counter.rows.<row>` | | Lines of the counter: `hkTotal`, `hkToday`, `capLeft`, `rankLeft` and `queue` on; `hkYesterday`, `hkAccount` and `session` off. |
| `alerts.tagSound` | `true` | Sound when a battleground is ready. |
| `alerts.tagSoundChoice` | `1` | Sound chosen, 1 to 4. |
| `alerts.tagSecondSound` | `true` | Second sound 10 seconds before the invitation expires. |
| `alerts.tagFlash` | `true` | Flash the game icon in the taskbar. |
| `alerts.tagCountdown` | `true` | Countdown frame on the screen. |
| `alerts.cap` | `true` | Weekly cap alert and login reminder. |
| `alerts.matchLine` | `true` | End of match line in the chat. |
| `data.useCommunity` | `true` | Use the values of share codes until the player has their own measures. |
| `export.names` | `false` | Character names in the CSV export (numbers otherwise). |
| `filters.bg` | `char = "current"`, `period = "season"` | The two dropdowns of the Statistics tab. |
| `characters.sort`, `characters.desc` | `"rank"`, `true` | Sort of the Characters tab. |
| `characters.showIgnored` | `false` | Show the ignored characters in the Characters tab. |

Filter values: `char` is `"current"` or `"all"`; `period` is `"week"`, `"lastweek"`, `"season"` or `"all"`. The queue times of the Statistics tab are always those of the faction played.

## `positions`

`[frame] = { point = "TOPLEFT", x, y }`, relative to the top left corner of the screen: `main` (the panel when it is alone; beside the PvP tab, it follows the character window), `counter`, `tag` (the countdown of the queue pop). The button of the PvP window is saved as `["pvp:<FrameName>"] = { x, y }`, relative to the top left corner of the column of tabs of the character window (`CharacterFrameModeTabs`), or of the frame chosen with `/blf attach`. `/blf reset` empties the table.

## `characters`

One record per character key.

| Field | Content |
| --- | --- |
| `name`, `surname`, `realm` | Name, surname (`nil` if none), realm (`""` on WoW Forever). |
| `class` | Class file name (`"WARRIOR"`), for the colors. |
| `faction`, `level` | Last values read. |
| `firstSeen`, `lastSeen` | First login with the add-on; last time seen (updated while playing and at logout). |
| `kills` | Lifetime honorable kills, the last readable value (as Honorable Kills Forever). A 0 is kept: it tells a bank character from a fighter with the same first name. |
| `days` | `["YYYY-MM-DD"] = honorable kills` of that game day; only days with at least one kill (the format of Honorable Kills Forever). |
| `rank` | Last rank read: `rank`, `earned` (points into the rank), `threshold` (points of the rank), `total` (season total), `capRank`, `capTotal` (weekly cap), `maxRank`, `week` (week of the season), `weekKey`, `season`, `time`. |
| `pending` | The match in progress, saved when entering the battleground so that it survives a `/reload` or a reconnection: the same fields as a match record (below) plus working fields (`enteredAt`, `startTotal`, `killsBefore`, `dayBefore`, ...). Removed once the match is recorded, or dropped after an hour. |
| `queues` | Queues in progress, by queue slot: `status` (`"queued"`, `"confirm"`, `"active"`), `name`, `key`, `faction`, `level`, `group` (group size), `queuedAt`, `est` (estimate of the game), `popAt`, `expiresAt`, `tag` (queue time), `src`, `count` (queues open at the same time), `asGroup` (`true` for a group queue). |
| `entered` | The queue that led into the current battleground, until the match takes it. |
| `session` | The current session: `start`, `day`, `kills` (honorable kills of the day at login). |
| `capAlertWeek` | Week key of the last weekly cap alert (once a week per character). |
| `ignored` | `true` for a character left out of the account total and chart. |

## `matches`

One record per match, oldest first. Beyond 5,000, the oldest are removed. Every field may be missing when the game did not give it.

| Field | Content |
| --- | --- |
| `time` | When the match was recorded (after leaving the battleground). |
| `start`, `ended`, `left` | Entering the battleground, end of the match (`PVP_MATCH_COMPLETE`), leaving. |
| `day`, `week`, `season`, `seasonWeek` | Game day, week key, season, week of the season. |
| `char`, `level`, `faction` | Character key, level and faction at the start. |
| `key`, `map` | Battleground key, and the instance identifier read in the battleground. |
| `result` | `"win"`, `"loss"`, `"draw"`, `"left"` (left before the end) or `"unknown"`. |
| `cta`, `ctaBG`, `ctaSource` | `true` if the battleground was the Call to Arms; the Call to Arms battleground of that day; where it came from: `"calendar"`, `"calendar-late"` (found in the calendar after the match), `"manual"` (set by the player) or `"game"` (flag of the game's list). |
| `ctaCheck` | `true` while the Call to Arms is not known for sure: the match waits for the calendar before being used as a measure. |
| `flags` | Battlegrounds flagged as holidays by the game's list (`isHoliday`), a set. |
| `gain` | Rank points of the match: season total after leaving minus the total when entering. Missing if unknown. |
| `gainInMatch`, `gainAtEnd`, `creditDelay` | The same difference read at the end of the match and on the scoreboard, and the seconds the points took to arrive. |
| `before`, `after`, `rankBefore`, `rankAfter` | Season total and rank, when entering and after leaving. |
| `capRank`, `capTotal` | Weekly cap when entering. |
| `capped` | `true` if the cap (or the maximum rank) may have cut the points: kept in the history, never used as a measure. |
| `seasonReset` | `true` if a new season started during the match (negative difference): no gain. |
| `duration` | Duration of the match as the game reports it. |
| `inBG`, `stay`, `gates` | From entering to the end of the match; from entering to leaving; from entering to the gates opening (`PVP_MATCH_ACTIVE`, if the client has it). |
| `hk` | Honorable kills during the match (difference of the counter of the day). |
| `hkScore`, `kb`, `deaths`, `honor`, `damage`, `healing` | The player's line of the scoreboard: honorable kills, killing blows, deaths, honor gained, damage done, healing done. |
| `queueTime`, `queueSrc`, `queueEst` | Queue time of the match; `"game"` (read with `GetBattlefieldTimeWaited`) or `"addon"` (measured by the add-on); estimate shown by the game. |
| `queues`, `group`, `requested` | Queues open at the same time, group size, and the battleground queued for when it is not the one entered. |
| `build`, `version` | Game build and add-on version. |
| `imported`, `migrated` | `"rpf"` for a match taken from Rank Points Forever (`migrated` as in its data). |

A match taken from Rank Points Forever whose character is not known yet, or cannot be told from another one with the same first name, has `char = "rpf:<Name>"` (its first name only, as Rank Points Forever saved it). At each login, it is linked to the only known character that can have played it: same faction, a level at least as high, and at least as many lifetime honorable kills as kills in the match. `imports.pendingRpf` counts these matches by first name.

## `queues`

One record per finished queue, oldest first, 3,000 at most: `char`, `key`, `faction`, `group`, `queuedAt`, `popAt`, `tag` (queue time), `est`, `src` (`"game"` or `"addon"`), `count`, `ended`, `season`, `cta` (`true` if the battleground was the Call to Arms), and `outcome`:

- `"entered"`: the player entered the battleground;
- `"declined"`: the invitation was declined;
- `"expired"`: the invitation expired;
- `"left"`: the player left the queue before the invitation;
- `"error"`: the game ended the queue with an error.

## `weeks`

`[week key] = { ... }`, one record per week seen (and the weeks imported from Rank Points Forever): `firstSeen`, `lastSeen`, `season`, `seasonWeek`, `capRank` and `capTotal` (cap of the week), `prevCapRank` and `prevCapTotal` (cap of the previous week), `cta` (Call to Arms battlegrounds, a set), `ctaSource` (where it came from, a set), `ctaStart` and `ctaEnd` (dates of the holiday in the calendar, `"YYYY-MM-DD HH:MM"`), `calendar` (holiday titles seen in the calendar, a set), `gameFlags` (battlegrounds flagged as holidays by the game's list, a set).

## `community`

`[contributorId] = { time, version, build, season, week, imported, values }`: the last code imported from each player. A newer code of the same player replaces the older one, so nothing is counted twice. `values` is `[battleground key] = { list, <value> = { value, count } }`, where `list` is the identifier of the battleground in the game's list and the values are those of the share code (see `docs/SHARE_CODE.md`): `pw`, `pl` (rank points of a win and of a loss), `pwh`, `plh` (the same in Call to Arms), `ta`, `th` (queue time, Alliance and Horde), `d` (duration), `hw`, `hl` (honor of a win and of a loss). These values are never mixed with the player's own statistics.

## `imports`

- `hkf = { time, characters, days }`: when the data of Honorable Kills Forever was taken, how many characters and days.
- `rpf = { time, dbVersion, matches, duplicates, weeks, pending }`: when the data of Rank Points Forever was taken, the version of its data, matches added, matches already there, weeks, matches waiting for their character.
- `pendingRpf = { [first name] = count }`: matches of Rank Points Forever not linked to a character yet.

Taking the data again (Options, Data, "Import again") never counts anything twice: a match is a duplicate when it has the same first name, the same battleground, and an end **or** entering time within 5 seconds of a match already there.

## Migrations

At each login, before the defaults are filled in, the table is brought to the current version, one step at a time (`ns.MIGRATIONS` in `Core.lua`). Each step checks what it reads: nothing is sure to be there.

- **1 to 2** (the panel with three tabs): `window.tab` becomes `"statistics"` for the old Battlegrounds tab, stays `"characters"`, and becomes `"summary"` for every other tab. `filters.history`, `filters.bg.faction`, `filters.bg.cta`, `filters.bg.bg` and `kills` are removed. A sort of the Characters tab on a column that is gone goes back to the rank. The saved positions of the PvP window button (`"pvp:<FrameName>"`) are removed, since the button has a new place. Matches, queues, weeks, characters and the days of honorable kills are not touched.
