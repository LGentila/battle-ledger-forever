# Share code format (BLF1)

A share code lets players pool their measures without add-on messages: a player copies their code (`/blf share`) and pastes it on Discord or a forum; another player imports it (`/blf import`, or the Import button of the share window). This document describes version 1 of the format, as written and read by `Share.lua`.

## What a code contains

No character name, no battleground name, nothing typed by the player:

- the format version (in the prefix);
- the version of the add-on and of the game;
- the season and the week of the season;
- the date the code was made;
- an anonymous contributor identifier, drawn at random once per account (`contributorId` in the saved variables);
- for each battleground, by its instance identifier (never its name), the values measured by that player.

## Characters

A code uses only letters, digits, `-` and `.` after its prefix `BLF1:`. Letters are lower case. There is never a `|` (the game's escape character) nor `*`, `_`, `~` or `` ` `` (Discord formatting). A code is shorter than 1,000 characters: if it would be longer, the battlegrounds with the fewest measures are left out.

## Layout

```
BLF1:<add-on>.<game>.<season>.<week>.<date>.<contributor>.<battleground>...<checksum>
```

The parts after the prefix are separated by `.`:

| # | Part | Example | Notes |
| --- | --- | --- | --- |
| 1 | Add-on version | `1-0-0` | `.` replaced by `-`; other characters than letters, digits and `-` removed |
| 2 | Game version and build | `1-60-1-64321` | same |
| 3 | Season | `1` | base 36, empty if unknown |
| 4 | Week of the season | `2` | base 36, empty if unknown |
| 5 | Date | `tpqc80` | Unix time in seconds, base 36 |
| 6 | Contributor | `k3x9q2ma` | lower-case letters and digits |
| 7 and after | One part per battleground | see below | sorted by identifier |
| last | Checksum | `4ef1x3` | see below |

Numbers are whole numbers of zero or more, written in base 36 with the digits `0-9a-z` (`489` is written `dl`).

### A battleground

The fields of a battleground are separated by `-`:

```
<instance>-<list>-<pw>-<pw n>-<pl>-<pl n>-<pwh>-<pwh n>-<plh>-<plh n>-<ta>-<ta n>-<th>-<th n>-<d>-<d n>-<hw>-<hw n>-<hl>-<hl n>
```

| Field | Meaning | Kind of value | Accepted range |
| --- | --- | --- | --- |
| instance | Instance identifier (`GetInstanceInfo`) | | above 0 |
| list | Identifier in the game's battleground list, when it differs from the instance and is known | | |
| pw, pl | Rank points of a win, of a loss | median of the last 3 measures | 0 to 500 |
| pwh, plh | The same during a Call to Arms | median of the last 3 measures | 0 to 500 |
| ta, th | Queue time (seconds) of the Alliance, of the Horde | median | 0 to 7,200 |
| d | Match duration (seconds) | mean | 60 to 10,800 |
| hw, hl | Honor of a win, of a loss | mean | 0 to 10,000 |

Each value is followed by its number of measures (`n`, 1 to 100,000). A value the player has not measured is left empty, with its number: `dl--2s-4-...`. Empty fields at the end of a battleground are left out. A value without its number, or a number without its value, is not used. Fields after the last known one are ignored: a later version of the add-on may add some without changing the format version.

Only measures count: values that come from other players' codes or from the built-in starting values are never put in a code.

### Checksum

The checksum is computed on everything between `BLF1:` and the last `.`, byte by byte, with additions only (Lua 5.1 has no bit operations), like Adler-32:

```lua
local a, b = 1, 0
for i = 1, #text do
    a = (a + text:byte(i)) % 65521
    b = (b + a) % 65521
end
checksum = b * 65536 + a -- written in base 36
```

Changing any single character of a code makes it invalid.

## Importing

A text may contain several codes and other words: every `BLF<n>:` followed by letters, digits, `-` and `.` is read (a `.` or `-` at the end, the end of a sentence, is left out). Each code is checked in this order, and refused with a clear reason when a check fails:

1. the prefix (`BLF1:`), then the version of the format: a code of a newer format asks to update the add-on;
2. the checksum, then the layout;
3. the contributor: your own code is refused;
4. the date: not more than 1 hour in the future (computer clocks are not all exact), not older than 120 days;
5. a more recent code of the same contributor already imported: the older one is refused.

Then each value is checked against its range: values out of range are ignored (the message says how many). A code with no value left is refused.

**A new code from a contributor replaces their previous code**: nothing is counted twice.

## Using the values

Imported values are saved in `community`, by contributor (see `DATA_FORMAT.md`), apart from your own measures. They are used as starting values until you have your own measure of the same value (your measure, then the community, then the built-in starting values). Values from several players are combined weighted by their number of measures: weighted median for rank points and queue times, weighted mean for durations and honor.

A battleground can have a different identifier in the game's list and as an instance. A value is looked up under the battleground's key, under its other identifier when the player's add-on knows it, and under the list identifier given in the code.

An option turns the community values off; another button deletes them all.
