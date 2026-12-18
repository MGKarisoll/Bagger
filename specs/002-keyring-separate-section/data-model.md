# Data Model: Keyring as a Separate Section

Amends 001 `data-model.md` (§ BagSlot, § CategorySection, § Layout). Nothing else changes; no saved
data changes.

## BagSlot (amended)

| Field | Type | Change |
|-------|------|--------|
| `keyring` | boolean | **New.** `true` when the slot's bag is the keyring (`bag == ns.Compat.KeyringBag()`), else `false`. Set on every scan. Keyring slots keep `specialty = true`. |

All other BagSlot fields are unchanged.

## CategorySection (amended)

| Field | Type | Change |
|-------|------|--------|
| `block` | boolean or nil | **New.** `true` only on the `KEYRING` section. A block always starts on a new row with `groupGap` above it (unless it is the first visible content), in both display modes. |

Section order from `Layout.Group`: `PINNED?`, categories in order, `EMPTY?`, `KEYRING?`.
`KEYRING` is omitted when the character has no keyring slots (FR-009).

### KEYRING section contents (FR-003, FR-004)

1. Occupied keyring slots (keys), bag/slot order.
2. Empty keyring slots, slot order (still `specialty = true`, still dimmed, still not counted).

No keyring slot appears in any other section; no carried-bag slot appears in `KEYRING`. A pinned item
located in the keyring is in `PINNED` only.

## Layout (amended)

- `DEFAULTS` unchanged (`groupGap = 6`).
- Flat mode: sections without `block` flow as one grid; a `block` section closes the grid's last
  row, adds `groupGap`, then lays out from column 1 on its own rows.
- Separate-groups mode: unchanged for ordinary sections; the block is positioned the same as in flat
  mode (it is simply the last group).
- Height with a block of `k` slots, `c` columns, `r` rows of the other content (0 when none),
  `g` groups already starting a row: the 001 formula with `rows = r + ceil(k / c)` and
  `groups = g + 1` (the block counts as one more group).
- `ColumnsFor(totalSlots, separateGroups, blockSlots)`: worst case adds one section and the block's
  rows.

## Free-slot count

Unchanged (001 FR-005): keyring slots are specialty and are in neither number.
