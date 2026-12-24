# Data Model: Empty a Bag with Shift+Right-Click

Runtime only. `BaggerDB`, its version and its migrations do not change. `BagSlot` and its facts
(001, 003) are read, never extended.

## Clicked bag and destinations

| Term | Rule |
|---|---|
| clicked bag | bag ID of the button's `HoverSource.bag` when it is a number >= 1 (`ns.BagHover.CanEmpty`): 1-4 and the reagent bag 5. Backpack (0) and `KEYRING` are excluded (FR-003) |
| source slots | records with `bag == clicked bag`, occupied, in slot order |
| destination slots | records with another `bag` and `keyring ~= true`, in bag order; for a free ordinary slot the backpack (bag 0) comes after all others (research R10) |
| specialty destination | `rec.specialty == true`; takes an item when `rec.reagentBag` and `facts.isReagent`, else when `ns.Sort.Accepts(rec.family, facts.itemFamily)` |
| ordinary destination | `rec.specialty ~= true`; takes every item |
| partial stack | same `itemID`, `count < maxStack` of the moved item |

## EmptyMove

One move, planned by `ns.Empty.NextMoves`. The first five fields are those of the sort's move
(003 data-model § Move), so the driver performs both alike.

| Field | Meaning |
|---|---|
| `kind` | `"merge"` (top-up: onto a partial stack) or `"free"` (into a free slot); also the kind of a refusal |
| `fromBag`, `fromSlot`, `toBag`, `toSlot` | the pickup pair |
| `itemID` | the moved item |
| `count`, `toCount` | counts in source and destination before the move (`toCount` 0 for a free slot) |
| `moved` | `min(count, maxStack - toCount)` |

Expected after the move: source `count - moved` (0 = empty), destination `toCount + moved` of
`itemID`. `Outcome` compares both slots with the before and expected contents: research R5.

## Job

What makes a run an emptying run. Created per click by `ns.Empty.NewJob`, held by the run until the
next start. A sort has no job.

| Field | Meaning |
|---|---|
| `bag` | the clicked bag |
| `stepFactor` | 12; the step limit is this times the sortable slots (sort: 3), research R4 |
| `NextMoves(slots, refused)` | the planner, bound to the bag |
| `Outcome(slots, move)` | `"done"`, `"unchanged"`, `"partial"`, `"refused"`, `"changed"` |
| `RefusedKey(move)` | `ns.Empty.RefusedKey(itemID, toBag, kind)`, the key for the run's `refused` set; always a value |

## Run (003 data-model § Sort run, extended)

States stay `IDLE` and `WAITING`; one instance for both kinds of run (FR-014).

| Event while `WAITING` | Sort | Emptying |
|---|---|---|
| click on the sort button, or an emptying click on a slot holding a bag | `CANCELLED`, silent | same |
| settled and unlocked | changed: next move; unchanged: `STUCK` | by `Outcome` (research R5) |
| the planner returns a move, `LOCKED` or `NOT_READY` while a spell or item effect is waiting | not checked | `SPELL` (also instead of `NOT_READY`), before any pickup |
| drop refused, item on the cursor | into a specialty bag: remember, go on; else `STUCK` | remember item, bag and kind, go on |
| watchdog after 3 s | `TIMEOUT` | move out, in this order: start checks; a slot outside the move differs: `CHANGED`; nothing locked and `unchanged`: remember as refused, go on; else `TIMEOUT`. No move out: `TIMEOUT` |
| refused move dropped, a slot of the next move is locked | as before: waits without a watchdog | waits with a new 3 s watchdog; still locked then: `TIMEOUT` (FR-010) |
| nothing left to move | `done`, silent | `done`; `EMPTY_LEFT` with the number of occupied source slots when above 0 |

Start checks, in this order: `UNAVAILABLE` (no pickup function), `COMBAT`, `CURSOR`, `WINDOW`; for an
emptying then the waiting spell: `UNAVAILABLE` when the client cannot tell, `SPELL` when one waits.

`env` has one more field for an emptying only: `spellWaiting` (true, false, or nil = cannot tell).

Stop reasons are those of 003 and the new `SPELL` (emptying only): `COMBAT`, `COMBAT_STARTED`, `CURSOR`, `PLAYER`, `CHANGED`, `WINDOW`,
`INTERACTION`, `NOT_READY`, `TIMEOUT`, `STUCK` (step limit only), `UNAVAILABLE`, `CANCELLED`.

## Window hold (`Logic/Hooks.lua` decider)

`heldTick`: the `GetTime()` value for which the window keeps its visibility, or nil. Set by
`Hold(now)`; ignored as soon as `now` differs. Never saved.

## Held layout and emptied bag (amendment, research R11 to R13)

Module-local state of `Sorter.lua`. Never saved, one value each.

| Field | Meaning |
|---|---|
| `begun` | an emptying has really begun (it was active after `run:Start`) and its end was not handled yet |
| `lastBag` | the ordinary bag whose slots are shown last among the empty slots, or nil |
| `lastSize` | the number of slots of `lastBag` when the order began |

| Event | `begun` | `lastBag` | Window |
|---|---|---|---|
| an emptying click begins a run | true | nil | slots keep their places from here on |
| a click that begins no run: empty bag, bag slot without a bag, refused start, nothing has a place | - | - | unchanged |
| during the run: flush, lock, item data, "separate groups" button | - | - | contents and free-slot count in place |
| end, reason not `WINDOW`, clicked bag ordinary and completely empty | false | the bag | one layout |
| end otherwise, also when the last move is still settling | false | nil | one layout |
| the bag holds an item, is gone, or has another size or kind | - | nil | usual order at the next layout |
| the window closes (Alt+Z included) without an emptying (a sort may be running) while `lastBag` is set | - | nil | one layout, hidden |
| a sort starts, runs or ends | - | - | as before |

"One layout" waits for `PLAYER_REGEN_ENABLED` when the game is in combat lockdown. A layout clears both
pending flags, `UI.layoutPending` and `Inventory.layoutPending`.

## Invariants

- The total count of every item over the carried bags is the same before and after every move
  (SC-002).
- Every move has `fromBag == clicked bag` and `toBag ~= clicked bag`, and never the keyring or bank.
- The cursor is empty after every pickup pair, unless the player filled it.
- A top-up is never planned when (item, bag, `merge`) is in the refused set, nor a free slot when
  (item, bag, `free`) is. One does not rule out the other (FR-008).
- An item is never planned into a bag that does not accept it.
- No pickup is issued while a spell or item effect is waiting for a target (FR-013).
- No slot changes its place while `Sorter.IsEmptying()` is true (FR-024).
- In combat no slot changes its place, and after every flush each slot already shown and the free-slot count
  match the records, with or without an emptying (FR-027). A placed slot without a record, because its bag
  is gone or smaller, looks empty; a slot that was not placed appears at the next layout.
- `lastBag` is nil while an emptying is active and after the window has closed.
- `lastBag` changes only the order inside the `EMPTY` section: not the set of slots, the order of items,
  the blocks or the free-slot count.
