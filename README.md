# Bagger

A World of Warcraft addon that replaces the separate bag windows with **one combined bag window**
and marks every item with a **colour-coded category**. It targets the **WoW Forever** client
(1.60.1, `## Interface: 16001`) and works on both ruRU and enUS clients. Written in Lua 5.1 with no
third-party libraries.

Bagger never acts on your items: it does not sort, sell, delete, equip, mail or move anything by
itself. Items are only used, moved or sold by your own clicks, exactly as in the default bags.

## Install

The repository root *is* the addon folder.

1. Link or copy the repository folder to `<WoW Forever>/Interface/AddOns/Bagger`. The folder name
   must be `Bagger` to match `Bagger.toc`.
   - Symlink (Linux/macOS): `ln -s /path/to/Bagger "<WoW Forever>/Interface/AddOns/Bagger"`
   - Windows (admin shell): `mklink /D "<WoW Forever>\Interface\AddOns\Bagger" "C:\path\to\Bagger"`
   - Or simply copy the folder.
2. Start the game (or type `/reload` if it is already running) and make sure Bagger is enabled on
   the character-select AddOns list.

The `specs/`, `tests/` and `.specify/` folders ride along harmlessly.

## Usage

| Command | What it does |
| --- | --- |
| `/bagger` | Toggle the combined bag window. |
| `/bagger debug` | Print diagnostics to chat (see [Reporting a problem](#reporting-a-problem)). |

The window also opens and closes with the normal bag keys and bag buttons; the default bag windows
(and the default keyring window) are not shown next to it.

### The window

- Items flow in **one continuous grid**, grouped by category in the fixed order below; empty slots
  come last. There are no category name headers: the colour of the item's corner brackets (top-right
  and bottom-left) tells the category. Every slot has the same Bagger-drawn frame.
- The **Hearthstone** is always shown first, whatever its category.
- If the client has a **keyring**, its slots appear after the carried bags as specialty slots
  (dimmed when empty).
- Title-bar buttons:
  - **`?`** opens the legend: each category name next to its colour, plus the dimmed-slot swatch
    for specialty and keyring slots.
  - **`G`** (`Г` on ruRU) toggles *separate groups*: each non-empty group starts on its own row.
- A **free/total slot counter** shows free slots in general-purpose bags only. Slots of specialty
  bags (quiver, ammo pouch, soul shard, herb, enchanting …), the keyring and reagent-type bags are
  not counted.
- Your **money** is shown in the window.
- The window is movable. Its position and the separate-groups choice are saved **per character**
  (`BaggerDB`).

## Categories

Items are classified by their **numeric item class/subclass IDs**, never by localized names, so
ruRU and enUS behave identically. If an item fits several categories, Quest wins, then Junk, then
Equipment, Consumables, Crafting, Miscellaneous.

| # | Category | Colour |
| --- | --- | --- |
| 1 | Quest | `#F2E14C` |
| 2 | Equipment | `#3CC8B4` |
| 3 | Consumables | `#E85A9C` |
| 4 | Crafting | `#C8964B` |
| 5 | Miscellaneous | `#8494B0` |
| 6 | Junk | `#A83C32` |

The order is the order items appear in the window.

## Reporting a problem

Type `/bagger debug` in game and include the output in your report. It prints the client version,
build and interface number, which `ns.Compat` API checks passed, the keyring bag and slot count,
hooks that could not be installed on this build, the empty-slot art in use and the duration of the
last full refresh.

## Project layout

```
Bagger.toc      addon manifest and file load order (a new .lua file must be listed here)
Core.lua        entry point, slash commands, login wiring
Compat.lua      the only place that touches client API differences
Inventory.lua   bag scanning and inventory events
Logic/          pure logic (no WoW API): categories, classifier, layout, DB, hooks, money
UI/             frames, item buttons, legend, money display
Locale/         enUS.lua (defaults) and ruRU.lua (overrides); strings go through ns.L
specs/          Spec Kit documents per feature (spec, plan, research, contracts, tasks)
tests/          busted unit tests (tests/unit) and helpers
```

## Development

Requires [luacheck](https://github.com/lunarmodules/luacheck) and
[busted](https://lunarmodules.github.io/busted/) on the machine (they are not part of the game).

```bash
luacheck .   # must report 0 warnings / 0 errors
busted       # runs tests/unit
```

Run both after every Lua change. Anything that needs the game client is verified by hand using the
in-game checklist in `specs/*/quickstart.md`.

Features go through [Spec Kit](https://github.com/github/spec-kit): `/speckit-specify` →
`/speckit-plan` → `/speckit-tasks` → `/speckit-implement`. The project rules (client API fidelity,
combat-safe and taint-free code, never acting on items, event-driven and pooled, self-contained)
are in the constitution: [.specify/memory/constitution.md](.specify/memory/constitution.md).
Releases are listed in [CHANGELOG.md](CHANGELOG.md).
