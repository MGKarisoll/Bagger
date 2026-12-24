# Bagger

A World of Warcraft addon that replaces the separate bag windows with **one combined bag window**
and marks every item with a **colour-coded category**. It targets the **WoW Forever** client
(1.60.1, `## Interface: 16001`) and works on both ruRU and enUS clients. Written in Lua 5.1 with no
third-party libraries.

Bagger moves items only while something you started is running: a sort (the sort button) or
emptying a bag (Shift+right-click on a bag's button on the game's bag bar). It moves them only
inside your carried bags. It never sells, deletes, uses, equips, mails or trades anything. Apart
from a sort and from emptying a bag, items are only used, moved or sold by your own clicks, exactly
as in the default bags.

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
(and the default keyring window) are not shown next to it. The one exception: with the window open,
Shift+right-click on the button of an equipped bag or of the reagent bag slot leaves the window open
(see [Emptying a bag](#emptying-a-bag)).

### The window

- The window and its legend are styled after the client's own map and quest log window: border,
  dark title bar, bag icon in the top-left corner. Where the client lacks that frame art, Bagger
  draws a plain border and title bar instead; everything works the same.
- Items of the ordinary bags flow in **one continuous grid**, grouped by category in the fixed
  order below; the empty slots of those bags come last (a bag you have just emptied has its slots
  at the very end of them, see [Emptying a bag](#emptying-a-bag)). There are no category name
  headers: the colour of the item's corner brackets (top-right and bottom-left) tells the category.
- Each **specialty bag** (reagent bag, quiver, soul bag, profession bag …) is its own block after
  the ordinary bags' slots and before the keyring, on a new row with a small gap above it: its
  items in the order they lie in the bag, then its empty slots (dimmed). Its items keep their
  category colours. With several specialty bags, the blocks follow bag order. The blocks are the
  same whether *separate groups* is on or off.
- Every slot, empty or filled, looks like a slot of the client's own bags: the client's empty-slot
  art as its background and the client's slot border. **Common and better** items also get the
  client's frame around the icon in the quality colour of the client's bags (grey for common);
  poor items get none. Where the client lacks one of these pieces of art, Bagger draws that piece
  itself: a plain dark square, a thin line, or a thin line in the quality colour.
- The **Hearthstone** is always shown first, whatever its category, even if it lies in a
  specialty bag.
- If the client has a **keyring**, its slots form the last block, below any specialty-bag blocks
  (dimmed when empty).
- While the window is open, pointing at a bag on the game's bag bar (backpack, bag slot, reagent
  bag slot, keyring) makes all of that bag's slots glow in the window, filled and empty, wherever
  they are shown (category groups, the pinned Hearthstone, empty slots, specialty-bag or keyring
  block). The glow ends when the mouse leaves or the window closes, and appears at once if the
  window opens with the mouse on a bag button (unless the window covers that button). There is no
  setting.
- Title-bar buttons:
  - The **sort button** (the default bag clean-up icon, left of `G`) sorts your bags: see
    [Sorting](#sorting).
  - **`?`** opens the legend: each category name next to its colour, the dimmed-slot swatch for
    specialty and keyring slots, then a text-only line for each specialty-bag block, in block
    order, naming the bag's kind (“Specialty bag” if Bagger has no name for it), and one for the
    keyring.
  - **`G`** (`Г` on ruRU) toggles *separate groups*: each non-empty group starts on its own row.
- A **free/total slot counter**, at the bottom left, shows free slots in general-purpose bags only. Slots of specialty
  bags (quiver, ammo pouch, soul shard, herb, enchanting …), the keyring and reagent-type bags are
  not counted.
- Your **money** is shown in the window.
- The window is movable. Its position and the separate-groups choice are saved **per character**
  (`BaggerDB`).

### Sorting

One click on the sort button puts the items of your carried bags in one fixed order:

1. The Hearthstone, then the categories in the order of the table below; empty slots come last.
2. Inside a category: higher quality first, then by item type, item subtype and item ID, and
   larger stacks before smaller ones. The order uses numbers only, so it is the same on ruRU and
   enUS, and the same items always end in the same arrangement.

Before placing, the sort **combines partial stacks** of the same item, and moves items into a
**specialty bag** that accepts them (quiver, soul bag, profession bag …) while it has room. Each
specialty bag is sorted inside; nothing is moved out of one. The keyring is never touched. In the
window, each specialty bag's sorted contents stay in that bag's block.

- A **second click** while the sort is running stops it. The button looks busy during a sort.
- Shift+right-click on an equipped bag's or the reagent bag's button also stops a running sort. It
  does not start emptying that bag.
- Sorting is **not possible in combat**, and a running sort stops when combat starts.
- A sort also stops, with one chat message, when you pick up or use up an item, when loot arrives,
  when you close the window, or when a vendor, bank, mail or trade window opens or closes. It never
  resumes by itself: click the button again to sort the bags as they are now.
- Nothing is ever left on your cursor, and no item is lost: a sort only exchanges, stacks and
  moves items between slots of your carried bags.

### Emptying a bag

To take off or replace a bag, open the Bagger window, hold Shift and right-click that bag's button
on the game's bag bar. This works for the four equipped bag slots and the reagent bag slot. Bagger
moves the bag's items into your other carried bags, one at a time. The bag stays equipped: you take
it off yourself.

- The window must already be open. If it is closed, Bagger moves nothing.
- Hold Shift only, without Ctrl or Alt.
- Items first fill up stacks of the same item. Then they go into a specialty bag that accepts them
  (the reagent bag too), then into another ordinary bag, and into the backpack's free slots last.
  The bag you take off needs a free slot in the backpack or another ordinary bag, because a bag
  can't be put into itself.
- While the bag is being emptied, every slot stays where it is and only what it shows changes, so
  an item may sit outside its group for a moment. The window is rearranged once, when emptying ends
  (after combat, if it ends in combat). A click on *separate groups* also shows then.
- An ordinary bag that was emptied completely has its slots shown last among the empty slots. This
  lasts until you close the window, something goes into the bag, you take it off or replace it with
  a bag of another size, or you start emptying another bag.
- Specialty bags and the reagent bag can be emptied too.
- If not everything fits, Bagger moves what it can. A chat message then says how many items stayed
  behind. It counts the slots of the bag that are still taken, so a stack counts as one.
- The backpack and the keyring cannot be emptied, and nothing is moved into the keyring or the bank.
- Emptying is **not possible in combat**. It also does not start while an item is on your cursor, or
  while a spell or item effect is waiting for a target (such as an enchant or a sharpening stone).
- Emptying stops, with a chat message, when combat starts, when a spell or item effect starts
  waiting for a target, when you pick up, move or use up an item, when loot arrives, when the bag
  is taken off or swapped, when you close the window, or when a vendor, bank, mail or trade window
  opens or closes. It also stops if item data is still loading or the game does not answer. It
  never resumes by itself: Shift+right-click the bag again to move the rest.
- To stop it yourself, click the sort button, or Shift+right-click an equipped bag's or the reagent
  bag's button. Nothing new starts with that click. While a bag is being emptied, the sort button
  looks busy.
- Nothing is ever left on your cursor, and no item is lost.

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
hooks that could not be installed on this build, what each part of the item slots is drawn with
(`slot background:`, `slot border:` and `slot quality:`, each `client art (...)` or `plain`), the
window's look (`skin: metal` for the client's frame art, `skin: plain` for Bagger's own) and the duration of the
last full refresh.

## Project layout

```
Bagger.toc      addon manifest and file load order (a new .lua file must be listed here)
Core.lua        entry point, slash commands, login wiring
Compat.lua      the only place that touches client API differences
Inventory.lua   bag scanning and inventory events
Logic/          pure logic (no WoW API): categories, classifier, layout, DB, hooks, money, bag hover,
                sorting, emptying a bag
UI/             frames, item buttons, legend, money display, bag bar hover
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
