# Battle Ledger Forever

**Your PvP ledger: rank points of each battleground, weekly cap, queue times, match history, honorable kills and every character of your account.**

Battle Ledger Forever is a World of Warcraft add-on made for **World of Warcraft Forever**. It records every battleground you play, learns how many rank points each battleground gives for a win and for a loss, and shows where your next rank is the fastest. It also times your queues, warns you loudly when a battleground is ready, counts your honorable kills, and follows every character of your account.

It replaces Rank Points Forever and takes its data. It can also take the data of Honorable Kills Forever, which can stay installed.

## Features

- **A panel beside the PvP tab**: it opens on the right of the character window when you show its PvP tab, in the game's own style, with the brown background of the character window. Elsewhere, it opens alone.
- **Rank points of every battleground**: points of a win and of a loss, matches needed for the next rank, rank points per hour, and the best battleground in green.
- **Weekly cap**: points left before the cap, the matches and hours it takes, an alert when it is reached, and a reminder at login. At the cap, the panel shows where to play for honor.
- **Call to Arms**: found in the game's calendar. You can also set it yourself until the weekly reset.
- **Every match recorded**: result, rank points, honor, honorable kills, killing blows, deaths, damage, healing, duration and queue time. Today's matches are in a tooltip, the last ones in the chat (`/blf log`), all of them in the CSV export.
- **Queue pop alert**: a loud sound (four to choose from), a second sound 10 seconds before the end, the game icon flashing in the taskbar, and a countdown on the screen.
- **Statistics of each battleground**: win rate, queue times of your faction, match durations, honor, kills, streaks and records, for one character or all of them, over a week, a season or all time.
- **Every character of your account**: faction, level, rank, points left before the weekly cap, honorable kills, and the account total.
- **A line in the chat after each match**: result, rank points, honor, honorable kills and duration.
- **On-screen counter**, **minimap button**, **button on the PvP window**, entry in the game's **add-on menu**, and a **key binding**.
- **Share codes**: pool your measures with other players, without any name inside.
- **CSV export** of all your matches.
- **Useful from the first login**: built-in starting values, so that nothing shows "?". They are replaced by your own measures as you play.
- **Combat-safe**: when the game hides a value (in combat or in a battleground), the add-on keeps the last known value and never shows a wrong number.
- **English and French**: texts follow your game client's language.
- **Lightweight**: no library, no dependency.

## The panel

**Beside the PvP tab.** Open the character window and show its PvP tab: the panel opens on the right of the column of tabs, where the panel of Rank Points Forever was. Close it there with its X (or the button on the PvP window) and it no longer opens by itself; open it there again and it does. You can also change this in the options (**Open the panel with the PvP tab**). Escape closes it without changing anything.

**Alone.** `/blf`, the minimap button, the game's add-on menu and the key binding (Key Bindings, **Battle Ledger Forever** section) open it anywhere. Drag its title to move it; its position is saved.

The panel uses the game's own frame, tabs and menus, so it looks like the rest of the interface. It opens on the last tab you used. The details are in the tooltips: hover anything.

**Summary**: the essentials, without scrolling.

- **Rank**: your rank, the season and the week, your season total, a bar to the next rank and the points left. The tooltip has the rank table, your rank in gold and the weekly cap in blue.
- **Weekly cap**: the rank of the cap, the time before the reset, a bar with the points left (red once the cap is reached), and how many matches and hours of play the best battleground needs to reach it. The tooltip gives the same for each battleground, and the cap of the past weeks.
- **Where to play**: one row per battleground, as in Rank Points Forever: points of a win and of a loss, rank points per hour, and the wins and losses needed for the next rank ("6 W / 22 L"). White values are measured, grey values are estimates, the best battleground is green, and the star marks the Call to Arms. Hover a row to see where each value comes from and how it is calculated. Right-click a row, or the Call to Arms line below, to set the Call to Arms yourself. At the weekly cap, the rows show the honor of a match and the honor per hour.
- **Today**: matches, wins and losses, rank points, honor and honorable kills, then the last match in one line. The tooltip lists today's matches, the session and your honorable kills (total, yesterday, account).
- **Status line**, only when something is going on: your queue and its usual time, the invitation and its countdown, the match in progress, or values hidden by the game.
- The first time, a welcome text says what was taken from Rank Points Forever and Honorable Kills Forever. **Got it** closes it for good.

**Statistics**: one row per battleground, plus all of them together: matches, win rate, average queue time (always your faction's: it depends a lot on the faction), match duration and honor. Two dropdowns: the character (this one or all) and the period (this week, last week, season, all time). Hover a row for the rest: median queue time, honor of a win and of a loss, honorable kills, killing blows and deaths, the current streak, the Call to Arms, the records, and the values of the community (share codes), which are never mixed with yours. **Share codes** opens the share window.

**Characters**: every character of the account, with its faction, level, rank, points left before the weekly cap ("reached" in green) and honorable kills, then the account total. Click a column to sort. Hover a character for its season total, its matches of the week and when it was last seen. Right-click it to ignore it (it leaves the account total), follow it again, or delete it. The character you are playing can't be deleted, but it can be ignored.

## Alerts

**Queue pop**: when a battleground is ready, the add-on plays a loud sound on the "Master" channel, flashes the game icon in the taskbar, and shows a countdown of the seconds left to enter. A second sound plays 10 seconds before the end if you haven't entered yet. The countdown can be moved, and closes by itself. The add-on cannot click **Enter** for you: the game doesn't allow it.

**Weekly cap**: when a match brings you to the cap, a line in the chat and a text on the screen tell you that battlegrounds give no more rank points before the reset (you can still earn honor). At login, a reminder if the character is already at the cap.

**End of match**: a line in the chat with the result, the rank points, the honor, the honorable kills and the duration of the match.

## Options

Press Esc, click **Options**, open the **AddOns** tab and select **Battle Ledger Forever**. You can also right-click the minimap button, or type `/blf options`.

**Display**

- **Open the panel with the PvP tab**: on by default.
- **Button under the tabs of the character window**: a small button under the column of tabs of the character window. It opens or closes the panel, and its tooltip shows the points of each battleground. Hold Shift and drag it to move it.
- **Minimap button**: left click opens the panel, right click the options. Drag it around the minimap.
- **On-screen counter**: a small frame on the screen, off by default. **Lock**: a locked counter can't be moved, and lets the clicks through. **Lines**: honorable kills (total, today, yesterday, account), points to the next rank, points to the weekly cap, session (matches, wins and losses, points, honor) and time in queue. **Counter position** puts it back in the middle of the screen.
- **Reset positions**: puts the panel, the counter and the buttons back in their default place.

**Alerts**

- **Queue pop: sound**, with the choice of the sound and a **Try** button.
- **Second sound 10 seconds before the end**.
- **Flash the game icon in the taskbar**.
- **Countdown on the screen**.
- **Weekly cap alert**.
- **End of match line in the chat**.

The game only plays sounds in the background if its own **Sound in background** option is on.

**Data**

- What was taken from Honorable Kills Forever and Rank Points Forever, and an **Import again** button.
- **Use the community values** and **Delete imported codes**.
- **Export**, **Share codes**, and **Forget measures** (the rank tables start again from the estimates; the matches are kept).

Settings apply to the whole account.

## Installation

- **CurseForge app**: search for "Battle Ledger Forever" and install it like any other add-on.
- **Manually**: unzip `BattleLedgerForever-1.0.0.zip` in the `Interface\AddOns` folder of your World of Warcraft Forever installation, so that you get `Interface\AddOns\BattleLedgerForever\BattleLedgerForever.toc`. Then restart the game.

The folder must be named `BattleLedgerForever` exactly. A folder named after this repository (`battle-ledger-forever`) won't load.

## Coming from Rank Points Forever or Honorable Kills Forever

1. **Log in once with all three add-ons enabled.** Battle Ledger Forever takes the data of Rank Points Forever (matches, weeks, Call to Arms) and of Honorable Kills Forever (characters, honorable kills day by day). It only reads their data: it never changes it. A message in the chat tells you what was taken.
2. **Then disable Rank Points Forever**: Battle Ledger Forever replaces it, and its panel takes the same place beside the PvP tab.
3. **Honorable Kills Forever can stay enabled** if you want to keep its panel. Neither the panel nor the button of Battle Ledger Forever covers it.

If an add-on was disabled at your first login, enable it for one session: its data is taken at the next login. You can also click **Import again** in the options. Nothing is ever counted twice.

Rank Points Forever only saved the first name of each character. Its matches go to the only one of your characters that can have played them: the only one with this first name, or the only one whose faction, level and lifetime honorable kills fit the match (a bank character with no kills is left out). A character Battle Ledger Forever doesn't know yet gets its matches when it logs in once. Until then, they are listed as "Name (RPF)" in the Characters tab; they also stay there when two characters with the same first name could both have played them.

## Share codes

Players can't send data to each other in the game, so Battle Ledger Forever uses codes to copy and paste.

- **Share yours**: type `/blf share` (or click **Share codes** in the Statistics tab). Your code is selected: press Ctrl+C and paste it on Discord or a forum.
- **Import others**: paste one or more codes in the box of the same window, then click **Import** (`/blf import` opens the window ready to paste).

A code contains no name: only the versions of the add-on and of the game, the season and week, the date, an anonymous identifier drawn at random once per account, and for each battleground the values you measured (rank points of a win and of a loss, in and out of the Call to Arms, queue time of each faction, match duration, honor).

Imported values are kept apart from your own statistics. They are used, until you have your own measures, instead of the built-in estimates. A newer code from the same player replaces their previous one, codes older than 120 days are refused, and values out of range are ignored. The format is described in [docs/SHARE_CODE.md](docs/SHARE_CODE.md).

## FAQ

**Where do the values come from?**
For each value (points, queue time, duration, honor), the add-on uses the best source it has: your own measures, then the values of the community (share codes), then built-in starting values, then an estimate from the forums. The tooltip of each value tells you where it comes from.

The built-in starting values are the medians of 46 matches measured with Rank Points Forever from 15 November to 8 December 2026: points, durations, honor and the identifier of each battleground. In these matches, Alterac Valley gave 0 rank point, won or lost. Queue times were not measured: 5 minutes until you have your own.

**Why are some values grey?**
They are estimates. They turn white once you have measured them yourself: after a few matches in that battleground.

**How are the rank points of a battleground measured?**
The add-on reads your season total when you enter the battleground and after you leave it. The points of a win (or of a loss) are the median of your last 3 measures in that battleground, separately in and out of the Call to Arms, for your whole account. A match is not used as a measure if you left before the end, if the weekly cap may have cut its points, if a new season started during it, or while the Call to Arms is not known for sure.

**How are the points per hour calculated?**

- Win rate, smoothed: `p = (wins + 1) / (matches + 2)`, so 50% without data. Your character's rate when it has 10 matches or more in that battleground, otherwise your account's rate for the same faction.
- Expected points of a match: `E = p × win points + (1 − p) × loss points`.
- Cycle: median queue time (same faction) + time spent in the battleground.
- Points per hour: `E / cycle`. The best battleground gives the most points per hour among those your character can enter.
- Wins for the next rank: points left divided by the points of a win, rounded up.
- At the weekly cap, battlegrounds give no more points: the best battleground is the one with the most honor per hour.

**The Call to Arms is wrong or unknown.**
The add-on reads it in the game's calendar. If the calendar doesn't show it, right-click a row of **Where to play** (or the Call to Arms line below it) in the Summary tab, or type `/blf cta`. Your choice lasts until the weekly reset.

**Where is the list of my matches?**
Every match is recorded and used for the statistics. Today's matches are in the tooltip of **Today** in the Summary tab, the last ones in the chat with `/blf log`, and all of them in the CSV export (`/blf export`).

**What can't the add-on do?**
The game limits add-ons: they can't enter a battleground for you, they can't read the combat log, the scoreboard is hidden until the end of the match, and some values are hidden in combat and in battlegrounds. Add-on messages are also blocked in battlegrounds and in custom channels, hence the share codes.

**How much space does it take?**
The add-on keeps your last 5,000 matches and 3,000 queues. Older ones are removed.

**The panel or the button doesn't appear beside the PvP tab, or covers something.**
Hold Shift and drag the button: its position is saved. If the game's PvP window has changed, hover it, type `/fstack` to find its name, then use `/blf attach <FrameName>`: the panel and the button go on that frame. `/blf auto` goes back to the automatic detection.

**Does the add-on send my data anywhere?**
No. Everything stays on your computer, in the add-on's saved variables file. Add-ons cannot access the internet, and Battle Ledger Forever sends no add-on message. The only thing that leaves your computer is the share code you choose to copy and paste yourself, and it contains no name.

**Something looks wrong.**
Type `/blf check`, copy the text (Ctrl+C) and paste it in an issue (see Feedback). It contains no character name.

## Slash commands

| Command | Effect |
| --- | --- |
| `/blf` | Open or close the panel |
| `/blf options` | Open the options |
| `/blf stats` | Rank, weekly cap and best battleground in the chat |
| `/blf log [n]` | The last n matches of the character in the chat (10 by default) |
| `/blf export` | All the matches as CSV text, to copy |
| `/blf share` | Your share code, and the box to import others |
| `/blf import` | The same window, ready to paste codes |
| `/blf cta` | The Call to Arms and the list of battlegrounds |
| `/blf cta <number or name>` | Set the Call to Arms battleground until the weekly reset |
| `/blf cta none`, `/blf cta auto` | No Call to Arms this week; back to the calendar |
| `/blf forget` | Forget the measures (asks for `/blf forget confirm`); the matches are kept |
| `/blf reset` | Put the panel, the counter and the buttons back in their default place |
| `/blf attach <FrameName>` | Put the panel and the PvP window button on another frame |
| `/blf auto` | Go back to the automatic detection of the PvP window |
| `/blf check` | A diagnostic to copy, without any character name |
| `/blf help` | List the commands |

`/battleledger` works the same as `/blf`.

## Feedback

Found a bug or have an idea? [Open an issue](https://github.com/LGentila/battle-ledger-forever/issues). The text of `/blf check` and screenshots help a lot.
