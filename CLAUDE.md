# CLAUDE.md

Battle Ledger Forever is an all-in-one PvP add-on for **World of Warcraft Forever** (client 1.60.1, interface 16001, Lua 5.1): rank points of each battleground, weekly cap, queue times and queue pop alert, match history, honorable kills, every character of the account. It replaces Rank Points Forever (RPF) and imports its data and that of Honorable Kills Forever (HKF).

**Read `ROADMAP.md` before you start** (in French: current state, plan, what to check in game, decisions, questions for the user). Update it before you finish. The specification of 1.0.0 is `docs/PROMPT-v1.md`.

## Where things are

- `BattleLedgerForever.toc`, `Bindings.xml`, `*.lua`, `UI/*.lua`: the add-on, at the root (the CurseForge packager expects the TOC there). Load order is the TOC.
- Logic, no interface: `Core.lua` (secret value helpers, events, timers, saved data, migrations, characters, log), `Rank.lua`, `Battlegrounds.lua` (list, keys, Call to Arms, calendar), `Kills.lua`, `Queue.lua`, `Matches.lua`, `Stats.lua` (all the calculations), `Import.lua`, `Share.lua`, `Export.lua`, `Diagnostics.lua` (`/blf check`), `Slash.lua`.
- `Locales.lua`: every text, English and French side by side (`KEY = { "English", "Français" }`). `Defaults.lua`: built-in starting values and default settings.
- `UI/`: widgets built from the game's templates with a drawing of their own as fallback (`Widgets.lua`), the panel docked to the PvP tab or alone (`MainFrame.lua`) and its three tabs (`Summary.lua`, `Statistics.lua`, `Characters.lua`), the share window, counter, buttons, alerts, options.
- `tests/`: `run.lua` (runner), `mock/wow.lua` (simulation of the game API: frames, templates and menus, events, time, queues, matches, calendar, secret values; `noTemplates` removes the game's templates, `noAtlases` its art), `lib/` (test functions, helpers), `fixtures/` (invented HKF and RPF data), one `test_*.lua` per module.
- `docs/`: `DATA_FORMAT.md` (saved data), `SHARE_CODE.md`, `CURSEFORGE.md`, `TEST-EN-JEU.md` (in-game test plan, French), `PROMPT-v1.md`.
- `reference/`: the code of RPF 1.1.0 and HKF 2.1.0, for reading only.
- The game's own interface code (frames, templates, art, API documentation) is public: the `forever` branch of github.com/Gethe/wow-ui-source, read file by file at `https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/<path>` (for example `Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PVPRankFrame.xml`). Read it before guessing how a frame of the game is built.

## Commands

```bash
lua5.1 tests/run.lua          # every test; a name filters the files: lua5.1 tests/run.lua matches
luacheck .                    # must give 0 warnings
tools/build.sh                # dist/BattleLedgerForever-<version>.zip, one BattleLedgerForever/ folder
```

The zip is never committed (`dist/` and `*.zip` are ignored). New test files must be listed in `tests/run.lua`.

## Rules

- **No library**, no dependency. No add-on messages (`C_ChatInfo.SendAddonMessage`, `C_BattleNet.SendGameData`): they are planned for 2.0. No protected function; on Blizzard frames, only `HookScript` on frames that are not protected.
- **Secret values**: the game can hide values (in combat, in battlegrounds). Call game functions through `ns.SafeCall`, and check every value read with `ns.Number`, `ns.String`, `ns.Bool` or `ns.IsUsable` before comparing, adding, concatenating, showing or saving it. Never invent a missing value. The mock raises an error on any misuse: `tests/test_secret.lua` plays a whole session for each kind of hidden value.
- **Never write to `HonorableKillsForeverDB` or `RankPointsForeverDB`**, and never read them before our own `ADDON_LOADED`.
- **No real character name anywhere in the repository** (code, tests, docs, commits): use invented names. Never commit `reference/SavedVariables/`.
- **Never hard-code the list of battlegrounds** for the logic: read it from the game. `Defaults.lua` only holds starting values.
- **Game texts**: only characters up to U+00FF, no `~`, no stray `|` (the game's escape character). Every text exists in both languages, and every text defined is used: `tests/test_locales.lua` checks it.
- **Languages**: code, comments, `README.md` and `CHANGELOG.md` in English; `ROADMAP.md` in French. Write to the user in French, with "tu", in simple sentences.
- **Do not stop to ask questions** when the user asked for a whole version: decide, write the decision and its reason in `ROADMAP.md`, and add the question to its "Questions pour l'utilisateur" section.
- **Git**: work on the branch the session gives, push regularly, no pull request, don't touch `main`, never publish on CurseForge. Commit messages in English, imperative, one per module or coherent step ("Add ...", "Fix ...").
- **Commit identity** (user's request): author and committer `LGentila <343023011+LGentila@users.noreply.github.com>`, with **no** `Co-Authored-By`, `Claude-Session` or other trailer, even if the session suggests one, and no model name anywhere in the repository. Git settings are not part of a clone: in a new session, run `git config user.name LGentila` and `git config user.email 343023011+LGentila@users.noreply.github.com` first, then check with `git log --format='%an <%ae> | %cn'`.
