<p align="center">
  <img src="docs/brand/logo-512.png" width="96" alt="Holy Moly logo">
</p>

<h1 align="center">Holy Moly</h1>

<p align="center">
  The Priest's healing companion for <b>World of Warcraft: Forever</b>.<br>
  Click-to-heal buttons with spell ranks, a fight box, a buff check and group chat lines, built around Forever's addon rules.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/WoW_Forever-1.60.1-c69b6d" alt="WoW Forever 1.60.1">
  <img src="https://img.shields.io/badge/class-Priest-f0f0f0" alt="Class: Priest">
  <img src="https://img.shields.io/badge/license-MIT-3c78d8" alt="License: MIT">
</p>

<p align="center">
  <img src="docs/screenshots/raid-heal-buttons.png" alt="Heal buttons in a 10-man raid during a boss fight">
  <br>
  <sub>Upper Blackrock Spire, Lord Valthalak: a 10-man laid out by role, Low+ ranks chosen, the health each player is missing in red.</sub>
</p>

## Features

- **Heal buttons.** One button per party or raid member that you click to heal, in combat too. Each shows the
  class icon, a role mark, the name, a health bar and their health in two lines, what they have over what they are
  missing ("1.2K" over "-600"), with mana under every mana user's name ("23% · 1,044"). A red border under the low-health threshold, gray beyond 40 yards, a colored glow
  and icons for debuffs you can dispel (one small icon in battlegrounds, so the name and health stay readable), and Weakened Soul and your Prayer of Mending (with its jumps left) on the
  button that has them.
- **Spell ranks.** A Low / Low+ / Mid / Mid+ / High row above the buttons picks the rank every click casts, so the
  small hits get a small heal and your mana lasts the dungeon.
- **The box.** Your healing, shield absorbs, dispels and the group's deaths (with how many you raised) since the
  last reset, with a fight timer. Hold Alt over it for healing per spell, who you healed and your recent fights.
- **Line buttons.** Report (healing, shields or dispels, with your real totals), Supplies, Thanks and Low mana, sent
  to Say, Yell, Party or Raid. About ten lines each with raid markers, some of them silly, never the same twice in a
  row.
- **Low mana.** Your mana on the heal buttons' top row and on its own bar. When a fight ends with your mana under
  the threshold, a "LOW MANA" line asks the group to wait before the next pull.
- **Buff check.** Out of combat, a button for each Priest buff someone in the group is missing or about to lose.
  One click casts it, the group Prayer version when two or more need it and you carry Sacred Candles.

## Install

1. Download this repository (**Code > Download ZIP**) or clone it.
2. Copy the `HolyMoly` folder into `World of Warcraft\_forever_\Interface\AddOns\`, so the path ends in
   `AddOns\HolyMoly\HolyMoly.toc`.
3. Start the game or `/reload`. Right-click the Holy Moly minimap button for the settings.

Holy Moly loads only on the Forever client.

## Usage

### Clicks on a heal button

| Click | Casts (default) |
|---|---|
| Left | Flash Heal |
| Shift + left | Lesser Heal |
| Middle | Renew |
| Shift + middle | Power Word: Shield |
| Right | Penance (your biggest heal until you learn it) |
| Shift + right | The biggest heal you know |
| Ctrl + left | Dispel Magic |
| Ctrl + right | Abolish Disease (Cure Disease until you learn it) |
| Alt + left | Tells them to come close: "&lt;name&gt;, come close to me! You are out of my range!" |

Every click can be changed in the settings. Hold Alt over a button for a tooltip with who it is and what each click
does.

### PvE and PvP clicks

A second set of clicks, with its own spell-rank level, for PvP. Set both once and pick when the PvP set is on: always,
in battlegrounds and arenas, or with your Primary or Secondary talents, so switching your spec switches the clicks.
Chat says which set is on when it changes, and the Alt tooltip shows "PvP clicks" while it is. The PvP set starts as
a copy of your clicks.

### Spell ranks

| Spell | Low | Low+ | Mid | Mid+ | High |
|---|---|---|---|---|---|
| Flash Heal | 2 | 3 | 4 | 6 | 7 |
| Greater Heal | 2 | 3 | 3 | 4 | 5 |
| Renew, Power Word: Shield | 3 | 4 | 5 | 8 | 10 |

The ranks with every rank learned. Lesser Heal and Heal follow the same rule: Low and Mid sit a quarter and half way
up the ranks you know, High is the top rank, Low+ and Mid+ fall between. Each level carries a PvP rank badge, the
choice is saved, and it switches in combat too. Hover the row to see the rank of each spell.

### Layout

- **Party:** the tank alone on the first row, then everyone else two by two; your own mana on top.
- **Raid of 10 or fewer:** each tank on a full row, then the healers, then the damage dealers, two by two.
- **Warsong Gulch (a battleground of 10 or fewer):** two by two, the front line first (whoever you mark with
  `/holy tank`, such as your flag carrier, then warriors, rogues, paladins, shamans and druids), then the back line
  (hunters, mages, warlocks, priests and healers), you last.
- **Arathi Basin and Darkspear Islands (a battleground of 15 or fewer):** the same order, with three narrower buttons
  to a row, so the grid stays about as wide as the spell-rank row.
- **20- and 40-man raids and Alterac Valley:** the tanks first, five to a row, then one row per group, your own group first.
- **Tank:** the group finder's tank role, a raid's main tank, or whoever you mark with `/holy tank`. Healers get a
  cross and damage dealers a sword.

Drag the heal buttons by the small Holy Moly icon at their top left; drag the box anywhere.

### Cast pop-up, for videos

Off by default. It shows people watching what you click: a mouse with the button you pressed lit, Shift, Ctrl or Alt
beside it, the spell's icon filling up while it casts and bursting when it goes off, and who it is for, with your last
two casts small beside it. It shows only when a spell really starts, so clicking again and again doesn't flood it.

Turn it on under "Show my casts" in the settings, for heal-button clicks or every spell. `/holy pop` (or "Place it" in
the settings) runs sample casts while you drag it where you want it and size it with the mouse wheel.

### Commands

| Command | Does |
|---|---|
| `/holy config` | Opens the settings (also Options > AddOns > Holy Moly) |
| `/holy heals` | Turns the heal buttons on or off (also Shift-click the minimap button) |
| `/holy preview`, `/holy preview 10`, `20`, `40` | Shows a sample party of 5 or a raid of 10, 20 or 40 where the heal buttons sit |
| `/holy pop` | Turns the cast pop-up on and lets you move and size it |
| `/holy tank`, `/holy tank clear` | Marks your target as a tank (again to unmark), or clears every mark |
| `/holy check` | Prints which click set is on, what each click is set to and, for a minute, the spell and rank it really casts |
| `/holy reset`, `/holy show`, `/holy hide` | Resets the totals, shows or hides the box |

The minimap button shows or hides the box on a click, toggles the heal buttons on Shift-click and opens the
settings on a right-click. Holy Moly is in the minimap's addon menu too.

### Settings

Options > AddOns > Holy Moly:

- **Box:** lock, size, recent fights in the tooltip, the minimap button.
- **Reports:** where the line buttons send.
- **Heal buttons:** bar style (Classic, Gilded, Gilded with class colors), size, width, the low-health threshold,
  what each click casts, the debuff display and the gray out-of-range buttons, with a party and a raid preview.
- **PvP clicks:** when the PvP set is on (never, always, in battlegrounds and arenas, or with the Primary or
  Secondary talents) and what each of its clicks casts.
- **Cast pop-up:** off, heal-button clicks or every spell, its place, size, how long it stays and the last two casts.
- **Buffs:** the buff check on or off; its description lists when each buff is due.
- **Mana:** the mana bar and its width, the low-mana warning and threshold, asking the group to wait after a fight,
  and the /oom emote with it.

## Screenshots

<p align="center">
  <img src="docs/screenshots/party-heal-buttons.png" alt="The box and the heal buttons in a five-man">
  <br>
  <sub>Scholomance: the box with the fight timer, and a party with the tank on its own row and Mid ranks chosen.</sub>
</p>

<p align="center">
  <img src="docs/screenshots/brd-heal-buttons.png" alt="The box and heal buttons in Blackrock Depths">
  <br>
  <sub>Blackrock Depths: Mid+ ranks, your mana at 35% on the top row, names in any alphabet as the game writes them.</sub>
</p>

<table>
  <tr>
    <td align="center" width="34%"><img src="docs/screenshots/box-after-raid.png" alt="The box after a raid boss"></td>
    <td align="center"><img src="docs/screenshots/settings-heal-buttons.png" alt="Heal button settings"></td>
  </tr>
  <tr>
    <td align="center"><sub>The box after Lord Valthalak: 21 deaths, one raised, and two buff-check buttons under it.</sub></td>
    <td align="center"><sub>The heal-button settings: bar style, size, width, threshold and each click.</sub></td>
  </tr>
</table>

## Built for Forever

Forever keeps the Midnight addon restrictions. In combat many values reach addon code as **secret values**
(`UnitHealth`, for example): an addon can hand them to a widget such as `StatusBar:SetValue`, but cannot compare,
do math on or print them, and `COMBAT_LOG_EVENT_UNFILTERED` is not available at all. Holy Moly works with that
instead of around it:

- The low-health border and the faint full-health buttons use the game's own `UnitHealthPercent` curves, so the
  game applies the threshold.
- Debuffs you can dispel are drawn by the game itself on the buttons; the addon never reads them in combat.
- Deaths are counted by Holy Moly itself (dead for 10 seconds and not in Feign Death, or still dead when the fight
  ends), and healing, absorbs and dispels come from Blizzard's built-in damage meter.

Quirks found so far: `UnitName("player")` returns the first and last name apart (`"Nima", "Ka"`) while cast targets
name people in full (`"Nima Ka"`); a single `|` in a chat message makes the server drop it (write `||`); /say, /yell
and /emote from addons outside instances only work straight from a click.

## Development

| Path | What |
|---|---|
| `HolyMoly/` | The addon: `Settings.lua` (saved variables and the options page, loads first), `HolyMoly.lua` (box, totals, tooltip, line buttons), `HealGrid.lua` and `HealGrid.xml` (heal buttons), `CastPop.lua` (cast pop-up), `Mana.lua`, `HotTimers.lua` (Weakened Soul and aura timers), `BuffCheck.lua`, `MinimapButton.lua`, `Media/` |
| `tools/make_icons.py` | Draws the logo and the trash icon |
| `tools/package.sh`, `.github/workflows/release.yml` | The release zip and the tag-triggered GitHub release ([docs/PUBLISHING.md](docs/PUBLISHING.md)) |
| `docs/screenshots/` | The screenshots here and on CurseForge |
| `docs/research/priest-addons.md` | What other Priest addons do, what Forever allows, the feature backlog |
| `reference/` | Offline developer references (below) |
| [CHANGELOG.md](CHANGELOG.md) | Release notes per version |

To play from a clone, link or copy `HolyMoly/` into the client's `Interface/AddOns/` and `/reload`.

### Target client

| | |
|---|---|
| TOC | `## Interface: 16001` (Forever 1.60.1) |
| Game type | `## AllowLoadGameType: forever` (internal name `camelot`) |
| `WOW_PROJECT_ID` | `18` (`WOW_PROJECT_CAMELOT`) |
| UI and API | Mainline (retail) UI, most APIs from 12.1.5 |
| Check in game | `/dump select(4, GetBuildInfo())` |

Before using an API, look it up in [reference/api/secret-values.md](reference/api/secret-values.md).

### References

| Path | What | Source |
|---|---|---|
| [reference/api/](reference/api/README.md) | Every API system, function, event, enum and widget method with its secret-value flags, as markdown; `api.json` holds the same data for tooling | Generated from Blizzard's API documentation |
| [reference/api/secret-values.md](reference/api/secret-values.md) | Every function and event whose values can be secret | Generated |
| [reference/api/events.md](reference/api/events.md) | Every event with its payload | Generated |
| `reference/wow-ui-source/` | Blizzard's UI code for the Forever client (FrameXML, Blizzard addons, API docs) | Git submodule, `forever` branch of [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source) |
| `reference/wiki/` | Guide pages: getting started, TOC format, events, saved variables, widget API, secret values, secure templates and taint, and the API change logs for Forever 1.60.1 and Midnight 12.0.0 to 12.1.5 | [warcraft.wiki.gg](https://warcraft.wiki.gg), CC BY-SA 4.0 |
| `reference/blizzard/` | Blizzard's WoW Forever development notes thread, saved by `tools/fetch_docs.py` and not committed | [Blizzard forums](https://us.forums.blizzard.com/en/wow/t/2360696) |

### Refresh after a new Forever build

```sh
git submodule update --init --remote reference/wow-ui-source   # newest forever branch
python3 tools/gen_api_reference.py                              # rebuild reference/api/
python3 tools/fetch_docs.py                                     # re-fetch wiki pages and Blizzard notes
```

Each generated file names the build it came from. Add a wiki page to `PAGES` in `tools/fetch_docs.py` to keep it
here as well. A fresh clone needs `git clone --recurse-submodules`.

## Support

Holy Moly is free. If it keeps your group alive and you want to say thanks:
[paypal.me/nim4k](https://paypal.me/nim4k).

## License

MIT, see [LICENSE](LICENSE).
