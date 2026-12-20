# Data Model: Sort Bags Button

Amends 001 `data-model.md` (§ BagSlot, § CategorySection). No saved data changes: `BaggerDB` stays
at schema version 2.

## BagSlot facts (amended)

| Field | Type | Change |
|-------|------|--------|
| `facts.maxStack` | number or nil | **New.** Maximum stack size of the item; `nil` while the item data is not loaded (research R5). |
| `facts.itemFamily` | number or nil | **New.** The item's bag-family bit mask (0 = fits no specialty bag); `nil` when the client cannot tell (research R10). |
| `facts.quality` | number or nil | **Amended.** Still the container API's value; when that is missing or negative, the 3rd return of `GetItemInfo`, else `nil` (research R5). |
| `family` | number | **New**, on the slot record. The bag's family bit mask; 0 for a general-purpose bag. Set on every scan next to `specialty`. |
| `facts.isReagent` | boolean | **New (T038).** `true` when the 17th return of `GetItemInfo` is `true` (the client's crafting-reagent flag); `false` otherwise, also while the item is not loaded. |
| `reagentBag` | boolean | **New (T038)**, on the slot record. `true` for the slots of a reagent bag (bag IDs above `NUM_BAG_SLOTS`). Such a bag has `family == 0` on this client and `specialty == true`. |

## Sortable slot and regions

A BagSlot takes part in sorting when `keyring ~= true` (spec FR-005; research R12). Sortable slots
are split into **regions** (research R10), each kept in bag order:

- the **general region**: every sortable slot with `specialty == false`;
- one **specialty region** per carried specialty bag (`specialty == true`: `family ~= 0`, or
  `reagentBag == true`).

A specialty bag **accepts** an item when `facts.itemFamily` is a number and shares at least one bit
with the bag's `family`. A reagent bag (`reagentBag == true`) is the exception: it accepts an item
when `facts.isReagent == true`, whatever the two families are (T038). Each region has its own target order; an item never leaves a specialty
region.

A sortable slot is **ready** when it is empty, or when `facts.quality`, `facts.classID`,
`facts.subclassID` and `facts.maxStack` are all numbers (research R5; `slot.pending` is not used:
a quest item is classified without a class ID). If any sortable slot is not ready, no move is
planned (reason `NOT_READY`).

## Sort order

Occupied slots are ordered by this key; empty slots follow (research R4). Components 3-7 are spec
FR-007 rules 1-5; component 1 is FR-007c and component 2 is FR-006. The key is the same in every
region (FR-005b, FR-007e).

| # | Component | Direction | Source |
|---|-----------|-----------|--------|
| 1 | pinned rank | ascending; not pinned = after all pinned | index of `facts.itemID` in `ns.Layout.PINNED_ITEMS` |
| 2 | category order | ascending | `ns.Categories.byKey[slot.category].order`; unknown category counts as MISC |
| 3 | quality | descending | `facts.quality` |
| 4 | class ID | ascending | `facts.classID` |
| 5 | subclass ID | ascending | `facts.subclassID` |
| 6 | item ID | ascending | `facts.itemID` |
| 7 | count | descending | `facts.count` |
| 8 | bag order | ascending | index in the region's slot list; only makes the comparison total, since slots that tie on 1-7 have the same content |

Components 3-5 are never missing when the order is computed, because a slot that lacks one is not
ready. No name, level, price, equipment slot or other localized or unlisted attribute is used
(spec FR-007a, Key Entities).

**Content equality**: two slots have the same content when both are empty, or both hold the same
`itemID` with the same `count` (two instances of one item ID, such as random-suffix gear, are the
same content). The bags are *sorted* when no merge and no stow is possible and, in every region,
each slot's content equals the content at the same index of that region's target order. The target
order of a region depends only on the set of contents in it, never on where they start (spec
FR-007b, SC-008).

## Window sections (amended, research R14)

Inside each category section `ns.Layout.Group` lists slots of general-purpose bags first, then
slots of specialty bags, each part in bag order (spec edge case; before this feature: plain bag
order). After a completed sort each part is therefore in sort order (spec US4-6). PINNED, EMPTY
and KEYRING are unchanged. The window is not otherwise re-ordered (spec FR-007d).

## Move

One step of a run. Both slots are sortable.

| Field | Type | Meaning |
|-------|------|---------|
| `kind` | `"merge"`, `"stow"` or `"place"` | merge: partial stack onto a partial stack of the same item; stow: from the general region into an empty slot of a specialty bag that accepts the item; place: exchange two slots of one region (the destination may be empty) |
| `fromBag`, `fromSlot` | number | slot picked up first |
| `toBag`, `toSlot` | number | slot picked up second (drop / swap / merge) |

Rules:

- Planning order: merges, then stows, then places (general region first, then specialty bags in
  bag order).
- Merge: an item has two or more stacks with `count < maxStack` in one region, or one in the
  general region and one in a specialty region. Inside a region `from` is the smaller stack, `to`
  the larger (equal counts: `from` is the later one in bag order). Across regions `from` is always
  the general-region stack.
- Stow: `from` is the first general-region slot whose item some specialty bag with an empty slot
  accepts; `to` is the first empty slot of the first such bag in bag order.
- Refused pairs: a move into a specialty bag (a stow, or a merge across regions) is not planned
  when the pair (item ID, destination bag) is in the run's `refused` set (research R10). The
  item is then treated as an ordinary item of the general region.
- Place: `to` is the first sortable slot whose content differs from its target; `from` is the
  first later slot whose content equals that target. When both hold the same item, `from` is the
  larger stack (research R3).
- A move is never planned on a slot whose `facts.locked` is true; the run waits instead.
- A batch (`NextMoves`) holds at most `ns.Sort.BATCH` moves (1 by default, research R8) and no two
  of them share a slot.

## Sort run

One click's worth of work (spec Key Entities). Lives in memory only. The spec's "running" is
`WAITING` here; "finished" is the `done` action, "cancelled" the stop reason `CANCELLED`, and
"stopped with a reason" any other stop reason.

| Field | Type | Meaning |
|-------|------|---------|
| `state` | `"IDLE"`, `"WAITING"` | idle, or waiting: for a batch to settle, or (empty batch) for a locked slot to unlock |
| `moves` | array of Move | the batch being waited on (one move while `BATCH` is 1); empty while waiting for a lock |
| `settled` | boolean | a bag flush has been seen since the batch was issued |
| `beforeID`, `beforeCount` | arrays | content of every sortable slot when the batch was issued (or the wait for a lock began), in slot-list order; reused for every batch (no-progress check on the batch's slots, `CHANGED` check on the others; research R15) |
| `refused` | set of (item ID, bag) | moves into a specialty bag the game refused during this run; emptied when the run ends (research R10) |
| `steps` | number | moves issued in this run |
| `limit` | number | 3 x the number of sortable slots at the start |
| `token` | number | increases on every start, move and stop; a watchdog with an old token does nothing |

### Transitions

```text
IDLE --click--> (checks) --move issued--> WAITING
                   |                         |
                   | nothing to do           | settled and unlocked --> plan next --move--> WAITING
                   v                         |                               |
                 IDLE (done, silent)         |                               +--none--> IDLE (done)
                                             +--click--> IDLE (cancelled, silent)
                                             +--stop reason--> IDLE (one message)
```

"Settled and unlocked" is reached at whichever comes last: the bag flush after the batch, or the
unlock of its last slot (research R2). When the next move needs a slot that is locked, the run
stays `WAITING` with an empty batch and plans again at the next unlock or flush. Every wait is
bounded by the watchdog.

Stop reasons (research R6, R11, R13, R15): `COMBAT`, `COMBAT_STARTED`, `CURSOR`, `PLAYER`, `CHANGED`, `WINDOW`,
`INTERACTION`, `NOT_READY`, `TIMEOUT`, `STUCK`, `UNAVAILABLE`, `CANCELLED`. A click while `WAITING` stops the run
with `CANCELLED` and no message (spec FR-013). Nothing is kept after a run ends.

## Invariants (spec SC-002, FR-009)

- The only item action is `ns.Compat.PickupItem`, always as a pair of calls in one frame on two
  sortable slots, issued only when the cursor is empty and the player is out of combat.
- After a pair the cursor is empty again: if the game refused the drop, the sorter puts the item
  back with `ns.Compat.ClearCursor()` in the same call; the run then stops, or, when the refused
  move went into a specialty bag, records the pair as refused and carries on (research R10, R13).
  The cursor is never cleared when the player filled it.
- The total count of every item ID over the sortable slots is the same before and after any move.
- Slots that are not sortable (the keyring) are never read for planning and never passed to
  `PickupItem`.
- No move takes an item out of a specialty region, and no move puts an item into a bag that does
  not accept it.

## Terms

| Spec term | Here and in the contract |
|-----------|--------------------------|
| group | category section (`ns.Layout.Group`); the part of a group in one region is what a sort orders |
| part of a group | the group's slots inside one region |
| general-purpose bag ("normal bag" in the clarification answers) | a bag whose `family` is 0; its slots form the general region |
| kind of item, item type, item subtype | `classID`, `subclassID` |
| running / finished / cancelled / stopped | `WAITING` / `done` action / `CANCELLED` / other stop reasons |
