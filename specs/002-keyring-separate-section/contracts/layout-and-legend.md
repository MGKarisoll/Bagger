# Contract Amendments: Layout, Inventory and Legend

Amends 001 `contracts/modules.md`. Only the listed signatures and rules change.

## `ns.Inventory`

```lua
-- BagSlot gains: keyring (boolean). ScanBag sets rec.keyring = (bag == ns.Compat.KeyringBag()).
-- Unchanged: specialty stays true for the keyring; OrderedSlots() order; FreeAndTotal().
```

## `ns.Layout`

```lua
ns.Layout.Group(slots) -> sections
-- Order: PINNED?, categories (Category.order), EMPTY?, KEYRING?.
-- slot.keyring == true slots go to KEYRING and nowhere else (unless pinned: then PINNED only).
-- KEYRING = { key = "KEYRING", visible = true, block = true, slots = keys then empty keyring slots }.
-- EMPTY no longer contains keyring slots (it keeps general-purpose, then other specialty, slots).
-- KEYRING is omitted when it has no slots.

ns.Layout.Compute(sections, opts) -> { positions, width, height, scale }
-- A section with block == true always starts on a new row with groupGap above it (not when it is
-- the first visible slot), regardless of opts.separateGroups. Ordinary sections: as before.
-- positions[i] indexing unchanged (concatenation of sections' slots in order).
-- No header positions (001 FR-014); no divider.

ns.Layout.ColumnsFor(totalSlots, separateGroups, blockSlots) -> integer
-- blockSlots optional (default 0), the number of slots in the block; totalSlots includes them.
```

## `ns.Legend`

```lua
ns.Legend.Rows(categories, hasKeyring) -> rows
-- Category rows as before ({ key, labelKey, color }), then, when hasKeyring is true,
-- { key = "KEYRING", labelKey = "KEYRING_SECTION" } with NO color field (text-only row).
-- The panel shows/hides that row on every Toggle from ns.Compat.KeyringBag() ~= nil.
```

## Locale

New key `KEYRING_SECTION` in `Locale/enUS.lua` ("Keyring") and `Locale/ruRU.lua` ("Связка ключей").

## Unchanged

`ns.Compat`, `ns.DB` (no schema change), `ns.UI` (`layoutAll` already walks `ns.Layout.Group`
sections in order), `ns.ItemButtons`, bag hooks, SavedVariables, `.toc`.
