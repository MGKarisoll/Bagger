# Quickstart: Validating "Empty a Bag"

Contracts: [contracts/empty-bag.md](./contracts/empty-bag.md). Data shapes:
[data-model.md](./data-model.md). Decisions: [research.md](./research.md).

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

No existing case in `sort_spec.lua`, `sorter_spec.lua` or `hooks_spec.lua` may be edited, only new
ones added (research R3), except the four in `sorter_spec.lua` that the amendment names.
In `bagbar_spec.lua` only the hook count per bag button changes (3 to 4; the backpack stays at 3).

**Amendment**: seven existing cases change, in their expected destination only: three in
`empty_spec.lua` and four in the "emptying" block of `sorter_spec.lua`, listed in research R10. No case
about the sort, and none in `sort_spec.lua`, `layout_spec.lua` or `inventory_spec.lua`, may be edited.

`grep` for the pickup call as in 003 quickstart §1: `PickupContainerItem` is named in `Compat.lua` only,
and `Compat.PickupItem` and `Compat.ClearCursor` are called from `Sorter.lua` only.
`grep -rn "RegisterForClicks" UI/BagBar.lua` gives no match.

Expected new unit coverage:

- **`empty_spec.lua`** (new), planner: each step of the destination order and its bag order; rest of
  a stack; two partials with one free slot; stacks placed earlier in the run; never the keyring or
  the clicked bag; a specialty bag as source; a full specialty bag; a refused
  top-up leaves that bag's free slots open and a refused free slot leaves its stacks open, while
  other items and bags are not affected; `RefusedKey` differs per kind; `NOT_READY` per missing detail, not for items in other bags, and
  not for a family nobody needs; `LOCKED`; malformed input. `Count`. `Outcome`: every row of
  research R5, including loot in the vacated slot and on the destination stack, and trades with equal
  counts and of a full stack.
- **Whole runs** through the real run with random bags, refusals and traded stacks: every run ends,
  totals never change, no refused place is tried again, nothing that still has a place is left. The
  worst case of research R4 (every top-up and free slot refused by all bags) ends without `STUCK`.
- **`sort_spec.lua`**: with a job, `OnRefused` into an ordinary bag goes on; `OnTimeout` per row of
  data-model § Run; without a job it always gives `TIMEOUT`; a refused move dropped while the next
  slot is locked waits with its own watchdog, after `OnRefused`, a refused outcome and `OnTimeout`;
  `spellWaiting` true or nil at the start,
  before the next move, while waiting for a lock and after the last move (silent end); a sort ignores
  it; a start while waiting cancels for all
  four combinations of sort and emptying.
- **`sorter_spec.lua`**: order of checks in `Empty`, including silence for an empty bag in combat and
  no cancel for a slot without a bag; message prefixes; `EMPTY_LEFT` with the right number and only
  when above 0; `IsEmptying`; no pickup while a spell is waiting; `spellWaiting` in `env` for an
  emptying only (the existing case for the sort's `env` stays unedited); loot in a slot of the move
  gives `CHANGED`; both forms of refusal; that wait stops with `TIMEOUT`.
- **`hooks_spec.lua`**: `Hold` keeps shown and hidden windows for its tick only and leaves
  `openedByGame` as it was.
- **`bagbar_spec.lua`**: `PreClick` on the five buttons only; every other mouse button, modifier or a
  closed window does nothing; hold comes before `Empty`; a failing `PreClick` hook keeps the hover.
- **`baghover_spec.lua`**: `CanEmpty`. **New `compat_click_spec.lua`**: `OnlyShiftDown` per
  modifier and with missing functions; `SpellWaiting` with each function, both and neither (nil). **New `locale_spec.lua`**: every `EMPTY_` key exists in both
  languages, and there is one per stop reason.

Added by the amendment:

- **`empty_spec.lua`**: another ordinary bag's free slot before the backpack's, also when that bag comes
  later; the backpack when it is the only one left, and until it is full; stacks in the backpack are
  still topped up in bag order; a specialty bag still comes before both. `EmptySize`: an empty ordinary
  bag, one item, specialty bag, reagent bag, keyring, no bag, malformed input.
- **`layout_spec.lua`**: `Group` with `lastBag`: its empty slots last and in slot order; the same set of
  slots; items, pinned item, specialty blocks and keyring unchanged; `lastBag` nil, unknown, without
  empty slots, or a specialty bag gives the result of today.
- **`sorter_spec.lua`**, with a counting `ns.UI.Refresh`: exactly one call for every way a run ends
  (finished, items left, each stop reason, cancelled by either button, watchdog, refused drop) and none for a
  refused start, an empty bag, a bag slot without a bag or a run that finds no place; none by a sort.
  The run is already idle at that call. `LastBag`: set and not set per data-model § Held layout; ended by
  an item (also one that leaves again), another size, a missing bag, a specialty bag, the next run and
  `WindowClosed`; kept by a refused start, by loot elsewhere and by a sort that leaves the bag alone.
- **`inventory_spec.lua`**: a flush in combat calls `RefreshContents` and still no `Refresh`; out of combat it
  does not; `OnLaidOut` drops the waiting layout.
- **`steady_window_spec.lua`** (new): the real `Inventory.lua`, `Sorter.lua` and `UI/Frame.lua` with
  a stub client. During a run no layout, buttons and free-slot count follow every move, also for a lock
  event, late item data and the "separate groups" button; one layout at the end; a run that ends
  under lockdown and settles later gives one layout after combat, with the two
  `PLAYER_REGEN_ENABLED` handlers in either order; closing during a run, after it and in combat;
  a sort still lays out at every flush. For FR-027 the case
  "a flush in combat without an emptying updates every slot and the free-slot count in place":
  no layout until combat ends, then one. Also in combat: a bag is taken off, and then one of the same,
  a smaller or a larger size is put on. Placed slots show the actual contents, or look empty (no icon, count
  or cooldown) when they are gone; no button moves or is created; one layout after combat, with the new
  slots. This case uses the real `UI/ItemButtons.lua`.

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload` (001 quickstart §2). Have
BugSack or `/console scriptErrors 1` on.

## 3. Client gates (run BEFORE implementing; paste the output back)

**G1: what happens on Shift+right-click.** Current Bagger version enabled, other addons
off, out of combat, nothing on the cursor. Enter the three lines once each, in this order:

```text
/run BB={CharacterBag0Slot,CharacterBag1Slot,CharacterBag2Slot,CharacterBag3Slot,CharacterReagentBag0Slot} print(#BB,IsControlKeyDown,IsAltKeyDown,IsMetaKeyDown)
```

Expected: `5`, then two or three `function: ...` values (the last may be `nil`).

```text
/run for i,b in ipairs(BB) do for _,e in ipairs{"OnMouseDown","PreClick","OnClick","OnMouseUp"} do b:HookScript(e,function(_,m,d) print(i,e,m,d,IsShiftKeyDown(),CursorHasItem(),GetTime()) end) end end
```

```text
/run for _,n in ipairs{"ToggleBackpack","ToggleBag","ToggleAllBags","OpenBackpack","OpenBag","OpenAllBags","CloseBackpack","CloseBag","CloseAllBags"} do hooksecurefunc(n,function(a) print("game",n,a,GetTime()) end) end
```

Expected: both print nothing and give no error. Then do these clicks, and note for each what you see
(window opens or closes, a menu appears, something is on the cursor):

- **a.** Bagger window open: Shift+right-click the first bag's button (next to the backpack).
- **b.** Window open again: Shift+right-click the reagent bag's button.
- **c.** Window closed: Shift+right-click the first bag's button.
- **d.** Window open: plain right-click the first bag's button.

`/reload` afterwards to remove the test hooks.

Expected for **a** (the last number is the time; yours will differ):

```text
1 OnMouseDown RightButton nil true false 5012.31
1 PreClick RightButton false true false 5012.44
game ToggleAllBags nil 5012.44
1 OnClick RightButton false true false 5012.44
```

plus an `OnMouseUp` line somewhere after `OnMouseDown`. There may be several `game` lines, other
ones, or none. The window probably closes: this version does not hold it open yet. **b** is the same
with `5` in front.

| What a and b print | Meaning | What is built |
|---|---|---|
| `PreClick` once, every `game` line after it and with the same time | as expected | the design as planned |
| `PreClick`, but no `game` line | the game does nothing visible | the same; the hold is harmless |
| no `PreClick` and no `OnClick`, only the mouse lines, and no `game` line | the button ignores right clicks | the handler goes on `OnMouseUp` (research R1) |
| `PreClick` twice, fourth value `true` then `false` | the button reacts to press and release | the window is held on both, emptying starts on the release only |
| `game` lines with a later time than `PreClick` | the game acts in a later frame | the hold gets a duration just above the difference, at most 0.5 s; if more, back to you |
| `game` lines before `PreClick`, or `game` lines without any `PreClick` | the game acts before Bagger can look | no safe fallback: back to you |
| sixth value `true` on `OnClick`, or the bag hangs on the cursor | the game picks up the bag on this click | no safe fallback: back to you |
| the game opens a menu or another window | the gesture already has a use | back to you |

**c** tells what the game does with the window closed (nothing changes there). **d** is the reference
for checklist row 5. If the first line prints `nil` for the Ctrl or Alt function, tell me: that key
then cannot be excluded.

### G2: a waiting spell or item effect

`/reload` first, so the test hooks of G1 are gone. Out of combat:

```text
/run print(SpellIsTargeting,SpellCanTargetItem) for _,e in ipairs{"OnMouseDown","PreClick","OnMouseUp"} do CharacterBag0Slot:HookScript(e,function(_,m) print(e,m,SpellIsTargeting(),SpellCanTargetItem()) end) end
```

Expected: two `function: ...` values. If one is `nil`, stop here and report the line (the clicks
below would only give an error).

You then need something that waits for a target. **Never use disenchanting.** Any of these will do:

- a sharpening stone, weightstone, weapon oil or armour kit from a vendor or the auction house; most
  need no profession;
- an enchant, if you have the profession;
- nothing suitable: a bandage, or a spell for a friendly target, used with no target selected, if the
  cursor then waits for one. The second value is then probably `false`; that is fine.

Clicks:

- **a.** Nothing waiting: Shift+right-click the first bag's button.
- **b.** Right-click the stone (or other item) so that the cursor waits for a target. Click no item.
  Shift+right-click the first bag's button. Note whether the cursor still waits afterwards, then press
  Escape.

Expected for **a**: one line each for `OnMouseDown`, `PreClick` and `OnMouseUp` with `RightButton`, then
`false` (or `nil`) twice. For **b** the same lines with `true true`. The order of `PreClick` and
`OnMouseUp` does not matter. Nothing is applied: a bag is not a valid target. `/reload` afterwards.

| What b prints as the third value | What is built |
|---|---|
| `true` at `PreClick` | the check as planned, also if the click cancels the effect afterwards |
| `true` at `OnMouseDown`, `false` at `PreClick` | the state is also remembered on the press |
| `false` everywhere, but the cursor was waiting before the click and no longer is | the click cancels the effect before any addon sees it: nothing can be applied, and the bag is emptied. This differs from US2-6: back to you |
| `false` everywhere, and the cursor still waits | the function does not notice this effect: back to you, nothing is built before that is solved |

| First line | What is built |
|---|---|
| both functions | `SpellIsTargeting` is used |
| only one is `nil` | the other one is used; I send you a shorter line for the clicks |
| both `nil` | Bagger cannot tell when an effect is waiting: back to you |

If G1 showed no `PreClick`, read the `OnMouseUp` line instead. If you have nothing that waits for a
target, send the first line and **a**. Implementation can then start, but rows 30 and 31 of §4 stay open,
and the feature is not finished until someone has run them.

Results go to research.md § Gate results. "Back to you" means a decision is needed before
anything is implemented (for G1: another trigger, FR-022).

## 4. In-game checklist (UNVERIFIED until run on the client)

Bagger only, other addons off, script errors on. Carry at least two ordinary bags and the reagent
bag. "Empty bag N" means: Shift+right-click its button with the window open. For each row record
PASS / FAIL / N/A.

**After the amendment** the whole list is run on the new build. What was already recorded
(research § Checklist results):

- Gate G2 click b keeps its result: that code does not change. Rows 30 and 31 are still to be run.
- The part of row 2 that passed (first bag) must be **repeated**: destinations, display and the end of a
  run have changed.
- Rows whose expected result changed: **2** and **26**. For rows 9, 11, 13, 18, 19, 22, 23, 25, 27 and 28 the
  expected result is the same, but the code behind them changed, so a result from an older
  build does not count.
- Rows 32 to 43 are new.

| # | Case | Expected | Spec |
|---|------|----------|------|
| 1 | Login and `/reload`; open and close the window in and out of combat | No Lua error, window as before | constitution |
| 2 | Enough room elsewhere: empty each of the four bags in turn | The bag ends empty and equipped, window stays open, no message; item totals unchanged. Taking the bag off works when a free slot is left in the backpack or another ordinary bag | US1-1, FR-005, SC-001, SC-002 |
| 3 | Empty the reagent bag | Same; items go to ordinary bags or the backpack | US1-2, US4-5 |
| 4 | Window closed: Shift+right-click bag buttons 10 times (close the window again when the game opens it) | Nothing moves, no Bagger message, also when the click opens the window | US1-3, FR-002, SC-005 |
| 5 | Window open: left-click, plain right-click, Shift+left-click, Ctrl+Shift+right-click, Alt+Shift+right-click, dragging a bag off and back; tooltip | As in the previous version; nothing is emptied | US1-5, FR-001, FR-005 |
| 6 | Window open: Shift+right-click the backpack and the keyring button | Nothing moves, no message | US1-4, FR-003 |
| 7 | An empty bag, and a bag slot without a bag; repeat in combat and with an item on the cursor | Nothing moves, no message | US1-6, FR-018 |
| 8 | In combat, window open: empty a filled bag | Nothing moves; "Опустошить сумку в бою нельзя."; window stays open; no "action blocked" | US2-1, FR-017, SC-006 |
| 9 | Start emptying a full bag and pull a mob; after the fight use an item from the window | Stops with the "combat started" message, does not resume; nothing on the cursor; the item works, no "action blocked" | US2-2, SC-006 |
| 10 | During a run pick up an item with the mouse; another time use up a potion | Stops with "you moved an item" / "contents changed"; your action is kept | US2-3 |
| 11 | During a run close the window (`B`, then Escape) | Stops with the "window was closed" message | US2-4 |
| 12 | After rows 9 to 11 empty the same bag again; once click immediately after the stop | The rest is moved. The immediate click may stop with "contents changed"; the next one works | US2-5 |
| 13 | During a run: click the sort button; Shift+right-click the same bag; another bag; an empty bag slot | The first three stop the run silently and start nothing; the empty slot does nothing. The next click starts normally | FR-014, FR-018 |
| 14 | During a sort: Shift+right-click a bag button | The sort stops silently, nothing is emptied, window stays open | FR-014 |
| 15 | During a run hover the sort button; keep the mouse on the bag button for another run | Button looks busy, tooltip says a bag is being emptied; the bag's glow stays | FR-015 |
| 16 | Vendor, bank, mail and trade window each: open it before the click; then open or close one during a run | Open before: works, items stay in the carried bags. During: stops with a message; nothing sold, banked, mailed or traded | FR-011, FR-013 |
| 17 | Loot something during a run | Stops with "contents changed"; loot and all items are there | FR-013 |
| 18 | During a run drag the bag being emptied off its button; if the game allows, drop another bag on it | Stops with a message; no Lua error; no item lost | FR-013 |
| 19 | Full inventory: fewer free slots elsewhere than items in the bag, no partial stacks; click, then click again | Free slots fill up; the number in the message equals the occupied slots; the second click moves nothing and gives the same number | US3-1, FR-016, SC-003 |
| 20 | No free slot and no partial stack elsewhere | Nothing moves; the message gives all items | US3-2 |
| 21 | Empty a full bag 3 times, timed (runs without refused moves); note your latency | Slowest at most 15 s, no stutter | SC-004 |
| 22 | In the bag: 5 of an item that has a partial stack elsewhere with room; then with room for only part | The stack is topped up first; the rest takes a free slot | US4-1, US4-2 |
| 23 | In the bag: a reagent and an ordinary item; the reagent bag has a free slot; then with the reagent bag full | Reagent into the reagent bag, else to an ordinary bag; the ordinary item never into the reagent bag | US4-3, US4-4 |
| 24 | Click with an item on the cursor | Bagger moves nothing and says why (the game itself may put the held item into the bag) | FR-012 |
| 25 | The bag holds the Hearthstone | It moves like any other item and is still shown first in the window | edge case |
| 26 | "Separate groups" on and off during a run | The window shows the actual contents all the time; the button changes at once, the slots stay where they are, and the chosen mode shows when the run ends | FR-021, FR-024, US5-5 |
| 27 | A normal sort, a cancelled sort, a sort interrupted by combat | As before, with the sorting messages | 003, constitution |
| 28 | Open and close the bags with `B`, with the bag buttons, and by visiting a vendor | As in the previous version | FR-005 |
| 29 | enUS client, if available: rows 2, 8, 19 | Same behaviour, English texts | FR-019, SC-007 |
| 30 | Make a sharpening stone, armour kit or similar wait for a target (never disenchanting), then empty a filled bag; repeat with an empty bag | Filled bag: nothing moves, the effect is applied to nothing, message that a spell or item effect is waiting. Empty bag: no message. Press Escape; the next click empties the bag | US2-6, FR-011, FR-012, FR-018 |
| 31 | Start emptying a full bag (one with many items) and right-click such an item in the window during the run; afterwards press Escape | The run stops with a message (waiting effect, or "you moved an item"); the effect is applied to nothing; no item lost | FR-011, FR-013 |
| 32 | Free slots in the backpack and in two other ordinary bags; empty a bag of items that do not stack. Then again with free slots left only in the backpack | The other bags fill up first; the backpack is used only when they are full, and may fill up completely | US4-6, US4-7, SC-009 |
| 33 | Empty a bag with items of several categories and watch the window, with "separate groups" off, then on | No slot moves during the run: items disappear from their slots and appear in others, and the free-slot number follows. At the end the window is rearranged once | US5-1, US5-2, SC-008 |
| 34 | During a long run point at slots that have just changed; also leave the mouse resting on a slot while its item leaves | The tooltip is that of the item shown; an empty slot has none. Under the resting mouse it changes or disappears (unverified, the template's own behaviour) | US5-4 |
| 35 | Start emptying a full bag and pull a mob; watch the window until the fight ends. If possible loot or drink something during the fight | The run stops; the window is rearranged at once or when the fight ends. In combat the slots stay put but always show what is really there, the free-slot number too. No "action blocked" | US5-3, FR-025, SC-006 |
| 36 | Free slots in bag 3 or 4; empty the first bag, "separate groups" off, then on | Its empty slots come after all other empty slots of the ordinary bags. Dropping the bag from the bag bar into the first empty slot shown works | US6-1, SC-010 |
| 37 | After row 36, each time anew: close and open the window; put an item into the bag; take the bag off; replace the bag by one with a different number of slots | Empty slots are in the usual bag order again | US6-2 |
| 38 | After row 36: pick the bag up from the bag bar and put it back in its place; then loot something that lands in another bag | Its slots are still last | edge cases |
| 39 | After row 36: enter combat, close and open the window, end combat | No error; after combat the empty slots are in the usual order | US6-2, FR-026 |
| 40 | After row 36: Shift+right-click the empty bag again; try to empty another bag with an item on the cursor; then empty another bag normally | After the first two nothing changes. After the third the first bag is no longer last; the newly emptied one is | US6-3, edge cases |
| 41 | Empty a bag for which there is too little room; empty the reagent bag | Empty slots in the usual order | US6-4 |
| 42 | After row 36: sort. Another time close the window during a run and open it again. After row 36 once more: hide the interface with Alt+Z and show it again | The sort looks as before, with the bag's slots last until an item lands in it. The reopened window shows the actual contents in the usual order. Alt+Z counts as closing the window: usual order again | edge cases, FR-025, FR-026 |
| 43 | No emptying: in combat with the window open, loot something and use up an item; if the game allows it, take a bag off and put one on during the fight | The slots and the free-slot count follow at once, no slot moves. Slots of a missing bag look empty, no old item stays visible, and clicking them gives no error. After combat the window is rearranged and new slots appear; no "action blocked", no stutter | FR-027, SC-011 |

Unit-tested only, because they cannot be produced on demand in game: a refused move, traded stacks,
unloaded item details, `TIMEOUT`, `STUCK`, `UNAVAILABLE`, and an effect that starts waiting during the
last move.
