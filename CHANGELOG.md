# Changelog

## 1.0.0 (2026-12-08)

First release. Battle Ledger Forever replaces Rank Points Forever and takes its data.

### Added

- **Window with six tabs**: Overview, Ranks, Battlegrounds, History, Kills and Characters. It opens with `/blf`, the minimap button, the button on the PvP window, the game's add-on menu or a key binding.
- **Rank points of each battleground**: points of a win and of a loss (median of your last 3 measures, in and out of the Call to Arms), wins needed for the next rank, rank points per hour, smoothed win rate, and the best battleground in green. Tooltips say where each value comes from.
- **Built-in starting values** (medians of 46 matches measured with Rank Points Forever), replaced by your own measures as you play: nothing shows "?" at the first login.
- **Weekly cap**: points left, wins, matches and hours to reach it, an alert when it is reached, and a reminder at login. Past weeks with their cap and Call to Arms.
- **Call to Arms** read in the game's calendar, a late calendar fixing the matches already recorded, and `/blf cta` to set it yourself until the weekly reset.
- **Match recording**: result, rank points, honor, honorable kills, killing blows, deaths, damage, healing, duration, queue time, group, level and faction. A match survives a `/reload` or a reconnection. Matches whose points may have been cut by the weekly cap are kept but never used as measures.
- **Queue times**: read in the game or measured by the add-on, per battleground and per faction, with every finished queue kept (entered, declined, expired, left).
- **Queue pop alert**: a loud sound on the Master channel (four sounds to choose from), a second sound 10 seconds before the end, the game icon flashing in the taskbar, and a countdown on the screen.
- **End of match line** in the chat.
- **Battlegrounds tab**: matches, win rate, queue times, durations, honor, kills, streaks and records of each battleground, with filters (character, period, faction, Call to Arms).
- **History tab**: every match with filters, details in the tooltip, deletion with a right click, CSV export.
- **Kills tab**: honorable kills of the character and of the account, and a chart day by day over 7, 30 or 90 days, split between battlegrounds and the open world.
- **Characters tab**: every character of the account with its rank, season points, weekly cap, matches of the week and honorable kills. Characters can be ignored or deleted.
- **On-screen counter** with the lines of your choice.
- **Minimap button**, **button on the PvP window** (its tooltip shows the points of each battleground), entry in the game's **add-on menu** and **key binding**.
- **Import of Rank Points Forever 1.1.0 and Honorable Kills Forever 2.1.0 data**, automatic the first time their data is found, without ever counting anything twice and without changing their data.
- **Share codes** (`/blf share`, `/blf import`): pool your measures with other players, without any name inside. Imported values are kept apart from your own statistics.
- **CSV export** (`/blf export`): matches, queues, weeks and ranks; characters numbered unless you choose to include their names.
- **Options** in the game's AddOns settings.
- **Slash commands**: `/blf` and `/battleledger`, with `options`, `stats`, `log`, `export`, `share`, `import`, `cta`, `forget`, `reset`, `attach`, `auto`, `check` and `help`.
- **Diagnostic** (`/blf check`): a text to copy for bug reports, without any character name.
- **English and French** texts.

### From Rank Points Forever 1.1.1

The two changes of Rank Points Forever 1.1.1, which was never published, are included:

- **Late calendar**: when you enter a battleground before the game has loaded its calendar, the Call to Arms is checked again after the match, and the match is fixed before it is used as a measure. The end of match line waits for this check.
- **More data per week**: the cap of the previous week and the dates of the Call to Arms in the calendar, shown in the tooltip of the past weeks (Ranks tab).
