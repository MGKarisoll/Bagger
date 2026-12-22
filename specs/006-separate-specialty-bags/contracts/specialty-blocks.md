# Contract Amendments: Bag Kinds, Layout, Inventory and Legend

Amends `specs/001-combined-bag-categories/contracts/modules.md` and
`specs/002-keyring-separate-section/contracts/layout-and-legend.md`. Only the listed signatures and
rules change. Data shapes: [data-model.md](../data-model.md).

## `ns.BagKinds` (new, `Logic/BagKinds.lua`, pure, no WoW API)

```lua
ns.BagKinds.LIST            -- ordered list { { kind = "QUIVER", bit = 1 }, ... }; the bit table
                            -- of research R2: QUIVER 1, AMMO 2, SOUL 4, ENCHANTING 64 (FR-009b).
ns.BagKinds.KindOf(family, reagentBag) -> kind (string)
-- reagentBag == true -> "REAGENT"; else first LIST entry whose bit is set in `family`;
-- else "GENERIC" (also for nil, 0, negative or non-number family). Never errors.
ns.BagKinds.LabelKey(kind) -> string
-- "BAG_KIND_" .. kind for a known kind ("REAGENT", LIST kinds, "GENERIC");
-- "BAG_KIND_GENERIC" for nil or an unknown value.
```

Loaded from `Bagger.toc` before `Logic/Layout.lua` (after `Logic/Classifier.lua`).

## `ns.Inventory`

```lua
-- BagSlot gains: bagKind (string or nil). ScanBag sets, on every scan,
--   rec.bagKind = (specialty and not keyring) and ns.BagKinds.KindOf(family, reagentBag) or nil
-- Unchanged: specialty / family / keyring / reagentBag rules, OrderedSlots() order, FreeAndTotal().
```

## `ns.Layout`

```lua
ns.Layout.Group(slots) -> sections
-- Order: PINNED?, categories (Category.order), EMPTY?, SPECIALTY_BAG*, KEYRING?.
-- A slot with specialty == true and keyring ~= true, unless pinned, goes to the SPECIALTY_BAG
-- section of its bag and nowhere else:
--   { key = "SPECIALTY_BAG", bag = slot.bag, kind = slot.bagKind or "GENERIC",
--     visible = true, block = true, slots = occupied slots, then empty slots (each in input order) }
-- One section per bag, in order of the bag's first slot in the input. Omitted when empty.
-- Category sections and EMPTY hold slots with specialty ~= true only (input order); the
-- general-then-specialty split of 003 FR-007d / 001 FR-014 is gone.
-- PINNED and KEYRING: unchanged.

ns.Layout.BlockKinds(sections) -> { kind, ... }
-- The `kind` of each visible SPECIALTY_BAG section with slots, in section order. {} when none.

ns.Layout.Compute(sections, opts) -> { positions, width, height, scale }
-- Unchanged rules; any number of block sections. Passes the list of visible block sizes to
-- ColumnsFor when opts.columns is not given.

ns.Layout.ColumnsFor(totalSlots, separateGroups, blocks) -> integer
-- blocks: nil, a number (one block of that many slots; 0 = none) or a list of block sizes.
-- totalSlots includes the block slots. Worst case adds, per block, ceil(size / columns) rows and
-- one group. Results for nil / 0 / a single number are unchanged from 002.
```

## `ns.Legend`

```lua
ns.Legend.Rows(categories, hasKeyring, bagKinds) -> rows
-- Category rows as before; then, for each kind in the optional list `bagKinds`,
--   { key = "SPECIALTY_BAG", labelKey = ns.BagKinds.LabelKey(kind) }   (no color field)
-- then, when hasKeyring, the KEYRING row as before. bagKinds nil or {} gives the 002 result.

ns.Legend:SetBagKinds(kinds)
-- Stores the list (copied). If the panel exists, shows one text-only row per kind after the
-- specialty-slot swatch row and before the keyring row, hides unused pooled rows, moves the
-- keyring row below them and resizes the panel. Pool size never exceeds the number of kinds
-- ever shown (bounded by ns.Compat.MaxBag()). Safe in combat (plain frame, text only).
-- Toggle builds the panel with the stored list.

ns.Legend.Width(labelWidths, margin) -> width
-- Pure. Panel width without the skin's side insets: the widest label beside the swatch column,
-- between two margins, never below 190. Toggle and SetBagKinds resize the panel with it, measuring
-- the labels of the shown rows, so no row runs past the border in any locale.
```

## `ns.UI` (UI/Frame.lua)

```lua
-- layoutAll(): after placing buttons, calls ns.Legend:SetBagKinds(ns.Layout.BlockKinds(sections))
-- (nil-safe if ns.Legend is not loaded). Nothing else changes; Refresh still defers layoutAll in
-- combat, so the legend entries change together with the blocks.
```

## Locale

New keys in `Locale/enUS.lua` and `Locale/ruRU.lua`: `BAG_KIND_REAGENT`, `BAG_KIND_GENERIC` and
`BAG_KIND_<kind>` for every row kept in `ns.BagKinds.LIST` (texts: research R2). Every key present
in both files.

## Unchanged

`ns.Compat` (no new API call), `ns.Sort`, `ns.Sorter`, `ns.ItemButtons`, `ns.DB` and
SavedVariables, bag hooks, `ns.Categories`, `ns.Classifier`.
