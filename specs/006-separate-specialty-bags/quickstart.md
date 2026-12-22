# Quickstart: Validating Specialty Bags as Separate Sections

Contracts: [contracts/specialty-blocks.md](./contracts/specialty-blocks.md). Data shapes:
[data-model.md](./data-model.md). Decisions: [research.md](./research.md).

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

Expected new or changed unit coverage:

- `BagKinds.KindOf`: `REAGENT` when `reagentBag` is true (any family); each table bit gives its
  kind; a mask with two known bits gives the first in table order; unknown bits, 0, nil, negative
  and non-number families give `GENERIC`. `LabelKey` for every kind, nil and an unknown value.
  Every `LabelKey` result exists in both locale files.
- `Inventory.ScanBag`: `rec.bagKind` set for a family bag and for the reagent bag, nil for ordinary
  bags and the keyring; re-derived when a bag is swapped. `FreeAndTotal` unchanged.
- `Layout.Group`: one `SPECIALTY_BAG` block per specialty bag (items in slot order, then empties),
  after `EMPTY` and before `KEYRING`, in bag order, also for a specialty bag in a middle bag slot;
  no specialty slot in a category or `EMPTY`; a pinned item in a specialty bag only in `PINNED`;
  empty-only and full bags; two bags of one kind give two blocks with the same `kind`; unknown
  kind gives `GENERIC`; no specialty slot gives the exact pre-feature result (FR-013).
- `Layout.BlockKinds`: kinds in block order; `{}` without blocks.
- `Layout.Compute`: several blocks, each on its own row with `groupGap`, same positions relative to
  each block in both modes; no block gives the 002 result.
- `Layout.ColumnsFor`: list form; nil, 0 and one number give the 002 values; two blocks count two
  groups and per-block rounding.
- `Legend.Rows`: one text-only row per kind, in order, before `KEYRING`; nil or `{}` gives the 002
  rows.
- `Sort` and `Sorter` specs pass unchanged (FR-015, SC-006).

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload` (setup as in 001
quickstart §2). Have BugSack or `/console scriptErrors 1` on.

## 3. Client gates (run before finalising the kind table (T012); paste the output back)

No gate blocks the layout: without answers the blocks still work and an unconfirmed kind shows
"Specialty bag". The answers fix the rows of `ns.BagKinds.LIST` (FR-009b, research R2). Each line
is one chat command, out of combat.

**G1 - Carried bags.** Prints, for bags 1 to 5: bag ID, family, the bag's item link, its item
class and subclass. Expected: bag 5 is the reagent bag with family 0 (as in 003). With a quiver,
soul bag or profession bag carried, its family is not 0. `nil` for class/subclass on the first run
means the item is not loaded yet: run again.

```text
/run local C=C_Container local I=C.ContainerIDToInventoryID or ContainerIDToInventoryID for b=1,5 do local _,f=C.GetContainerNumFreeSlots(b) local l=GetInventoryItemLink("player",I(b)) local c,s=select(12,GetItemInfo(l or 0)) print(b,f,l,c,s) end
```

**G2 - Bag kinds this client has.** Lists container subclasses (class 1) and quiver subclasses
(class 11) by number with their client names. Report every line that prints a name; the names are
only for reading, the code never uses them.

```text
/run local g=GetItemSubClassInfo or C_Item.GetItemSubClassInfo for i=0,15 do print(1,i,g(1,i)) end for i=0,4 do print(11,i,g(11,i)) end
```

**G3 - Family bits of sample bags.** Run twice (the first run may print `nil` while items load).
Expected on a client with standard bits: `2101 1`, `2102 2`, `21340 4`, `22250 32`, `22246 64`,
`23774 128`, `24270 512`, `29540 1024`, `34482 8`, `39489 16`. A `nil` on both runs means the client
does not know that bag.

```text
/run local f=C_Item.GetItemFamily for _,i in ipairs({2101,2102,21340,22250,22246,23774,24270,29540,34482,39489}) do print(i,f(i)) end
```

Kinds seen in G2 but without a sample in G3 (tackle box, cooking bag, or a kind this client added)
keep or get a row only when the player can show its family bit (G1 with such a bag carried);
otherwise they show "Specialty bag" and this is recorded in research.md.

## 4. In-game checklist (UNVERIFIED until run on the client)

Most rows use the reagent bag (bag 5), the specialty bag the player carries. Rows marked
"other specialty bag" need a quiver, soul bag or profession bag; skip them if none is available
and say so.

| # | Steps | Expected | Spec |
|---|-------|----------|------|
| B1 | `/reload`; log in with a reagent bag holding some items and some empty slots | No Lua error (BugSack or `/console scriptErrors 1`) | Constitution gate |
| B2 | "Separate groups" off; open the window | Ordinary bags' items and empty slots form one grid; the reagent bag's items (in bag order), then its empty (dimmed) slots, form a block on a new row with a small gap above it; then the keyring block | FR-001..FR-004, US1-1/2 |
| B3 | Look through the category groups | No item of the reagent bag is in them; items in the block carry the same category colour brackets as before | FR-006, FR-007, US1-3 |
| B4 | Turn "separate groups" on, then off again | Only the ordinary groups change; the reagent block keeps its place, gap and order in both modes | FR-008, US1-4/5, SC-003 |
| B5 | Window open: put a reagent into the reagent bag, take one out | It appears in / leaves the block only, never in the grid above | FR-014, US1-6 |
| B6 | Open the legend ("?") | After the categories and the specialty-slot swatch: a text-only "Сумка с реагентами" ("Reagent bag" on enUS), no swatch, then "Связка ключей" | FR-009, FR-009a, US3-1, SC-004 |
| B7 | Read the footer; compare free slots counted by hand in the ordinary bags | Footer counts ordinary bags only, as before | FR-010, US3-3, SC-006 |
| B8 | Click, right-click, drag and shift-click (link) an item in the block, out of combat and in combat | Works like any item; no "action blocked by an addon" | FR-011, US3-4, Principle II |
| B9 | Unequip the reagent bag (window open), then equip it again | Block and legend entry disappear, then come back, without reopening the window | FR-014, US2-3 |
| B10 | Enter combat; move a reagent into or out of the reagent bag; leave combat | Item stays visible and usable during combat; block is correct after combat ends. Still in combat, close and open the window: it opens and closes, and the blocks are shown | FR-014, edge case "Combat" |
| B11 | Fill every ordinary bag; leave room in the reagent bag | Footer shows 0 free; no empty slot in the grid above; the reagent bag's empties are in its block; the window fits the screen or is scaled down | Edge cases, 001 FR-014a |
| B12 | Fill the reagent bag; then empty it completely | Full: block of items only. Empty: block of dimmed empty slots only | Edge cases |
| B13 | At a vendor, sell an item from the block; at the bank and at the mailbox, open the window and use an item of the block | Sold / used like any item; no error; the blocks stay as in B2 | FR-011, Constitution gate |
| B14 | Press Sort with a mixed inventory; compare with the result of the build before this feature (same inventory) | Same final content of every bag; the reagent bag's sorted contents are in its block | FR-015, US3-5, SC-006 |
| B15 | Start a sort and interrupt it (click Sort again, or enter combat) | Sort stops as in 003; items moved into the reagent bag so far are in its block; no error | FR-015, edge case "sort in progress", Constitution gate |
| B16 | Other specialty bag: carry one (quiver, soul bag, profession bag) with matching items, in a middle bag slot if possible | Its own block, after the ordinary bags' slots, in bag order with the reagent block (reagent block last, directly above the keyring); never splits the ordinary grid | FR-001, FR-005, US2-1/2 |
| B17 | Other specialty bag: open the legend | One entry per block in block order, e.g. "Колчан", then "Сумка с реагентами", then "Связка ключей"; two bags of one kind give two identical entries; only quiver, ammo pouch, soul and enchanting bags (besides the reagent bag) have their own name, any other reads "Специальная сумка" ("Specialty bag" on enUS) | FR-009, FR-009a, edge cases |
| B18 | Character with no specialty bag (unequip the reagent bag), both display modes | Window as before the feature: no extra row, gap or legend entry | FR-013, US3-6, SC-005 |
| B19 | Switch the client to enUS if possible; repeat B2 and B6 | Same blocks; English legend texts | FR-009, FR-018 |
| B20 | Open the legend ("?") on ruRU; then once more with the window at the right edge of the screen | Every line, including "Специальный слот (не учитывается)", ends inside the panel's border with a small margin, from the first opening after `/reload`; the panel stays on screen and does not overlap the window. On enUS (B19) it is inside too | FR-009 |

Unit-tested only (cannot be produced on this client): a character without a keyring (blocks are
then last; the keyring always exists here), a pinned Hearthstone inside a specialty bag (the
Hearthstone cannot go into the reagent bag). A kind with no name (`GENERIC`) can be checked in B17
only with such a bag (for example a herb or mining bag); otherwise it is unit-tested only.
