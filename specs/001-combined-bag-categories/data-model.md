# Data Model: Combined Bag with Item Categories

**Feature**: `001-combined-bag-categories` | **Date**: 2026-12-17 | **Plan**: [plan.md](./plan.md)

All entities are in-memory Lua tables, except **WindowSettings**, which is persisted in
`BaggerDB`. Pure entities (Category, ItemFacts, Classification, Layout) have no WoW API
dependency and are unit-tested.

## Category (static, `Logic/Categories.lua`)

| Field | Type | Notes |
|---|---|---|
| `key` | string | `"QUEST"`, `"JUNK"`, `"EQUIPMENT"`, `"CONSUMABLE"`, `"CRAFTING"`, `"MISC"` |
| `precedence` | integer 1–6 | Classification order (FR-010): QUEST 1, JUNK 2, EQUIPMENT 3, CONSUMABLE 4, CRAFTING 5, MISC 6 |
| `order` | integer 1–6 | Display order (FR-014): QUEST 1, EQUIPMENT 2, CONSUMABLE 3, CRAFTING 4, MISC 5, JUNK 6 |
| `color` | `{r,g,b}` 0–1 | See research R8 |
| `labelKey` | string | Locale key for the legend (the window shows no category headers, FR-014) |

The class table maps classID to a category key, for classes that map as a whole:

| classID | Category |
|---|---|
| 0 Consumable | CONSUMABLE |
| 2 Weapon, 4 Armor, 6 Projectile | EQUIPMENT |
| 7 Trade Goods, 9 Recipe | CRAFTING |
| 12 Quest | QUEST |
| 1, 3, 5 Reagent, 8, 10, 11, 13 Key, 14, 15, and any unlisted class | MISC |

Keys therefore classify as MISC with no table change (the keyring amendment adds no rule here).

No subclass overrides are needed for this feature: every listed subclass follows its class. The
table still accepts `[classID] = { default = KEY, [subclassID] = KEY }`, so the placements in the
spec's Assumptions can change without code edits.

**Validation**: the six keys are unique; precedence and order are each a permutation of 1–6;
each colour has a Euclidean RGB distance of at least 20 (on a 0–255 scale) from every quality colour
listed in research R8, qualities 0–7 (checked by a unit test).

## ItemFacts (per occupied slot, from `Compat`)

| Field | Type | Source |
|---|---|---|
| `itemID` | integer | container info |
| `link` | string | container info |
| `texture` | fileID/path | container info |
| `count` | integer | container info |
| `quality` | integer 0–7 or nil | container info |
| `locked` | boolean | container info |
| `classID` | integer or nil | `GetItemInfoInstant` → `GetItemInfo` fallback |
| `subclassID` | integer or nil | same as `classID` |
| `isQuestItem` | boolean | quest info API |
| `questID` | integer or nil | quest info API (non-nil = quest starter) |

A slot whose `classID` is nil is **pending** (FR-011). The keyring's slots yield the same
ItemFacts as any bag's (keys: class 13).

## Classification (`Logic/Classifier.lua`)

`Classify(facts) → categoryKey, isPending`. The first matching rule wins (FR-010):

1. `isQuestItem` or `questID ~= nil` or `classID == 12` → QUEST
2. `quality == 0` → JUNK
3. `classID == nil` → MISC
4. class/subclass table lookup → its key
5. otherwise → MISC (FR-012b)

`isPending` is true whenever `classID` is nil, whichever rule matched. A grey item whose class
is not yet known is therefore JUNK and pending, and becomes QUEST if it turns out to be class 12.

The function is deterministic and never raises, whatever the input (nil fields included).

## BagSlot (runtime, owned by `Inventory.lua`)

| Field | Type | Notes |
|---|---|---|
| `bag` | integer 0..`ns.Compat.MaxBag()`, or `ns.Compat.KeyringBag()` | carried bags (backpack, 4 bag slots, reagent bag slot 5; see research.md) plus the keyring when `KeyringBag()` is not nil (bag `-1` on this client, R14; FR-019, FR-021); the keyring has `ns.Compat.GetNumSlots(-1)` = `min(GetKeyRingSize(), API count)` slots, 8 here, not the API's 32 |
| `slot` | integer ≥ 1 | |
| `specialty` | boolean | true when the slot's bag accepts only certain items (`ns.Compat.GetBagFamily(bag) ~= 0`); always false for the backpack; **always true for the keyring bag**: the family API returns 0 for it on this client (verified, R14); re-read on every `ScanBag` (research R13) |
| `facts` | ItemFacts or nil | nil = empty slot |
| `category` | key or nil | nil when empty |
| `pending` | boolean | waiting for `GET_ITEM_INFO_RECEIVED` |
| `button` | Button | pooled; fixed to this (bag, slot) while the bag size is unchanged |

**State transitions**

```text
empty ──item arrives──▶ occupied(pending) ──info received──▶ occupied(classified)
  ▲                         │                                   │
  └──────item leaves────────┴────────────item leaves────────────┘
occupied(classified) ──locked──▶ locked (category frozen) ──unlocked──▶ re-check
```

While `locked`, the category is not recomputed (spec edge case: no reclassification mid-action).
Exception: a slot that becomes occupied while already locked has no previous category to keep,
so it is classified normally; every occupied slot always has a category (FR-008). The same
applies when the `itemID` in a locked slot differs from the one that was classified. On unlock
the slot is re-classified, and a re-layout is requested if the category changed.

**Bag order** (used wherever "bag order" appears): the carried bags by ascending bag ID
(0..`MaxBag()`), then the keyring. The keyring's bag ID is negative, so a plain numeric sort would
put it first; the caller (`Inventory`) therefore supplies the slots already in bag order and
`Group` keeps the input order (it never re-sorts by bag ID).

## CategorySection (built by `Logic/Layout.lua` `Group`; no header is drawn)

A *category group* in the player's terms. It has no label: the window shows no category names
(FR-014); the corner-bracket colour and the legend identify the category.

| Field | Type | Notes |
|---|---|---|
| `key` | category key, `"PINNED"` or `"EMPTY"` | `PINNED` is always first, `EMPTY` always last |
| `slots` | array of BagSlot | bag order kept (carried bags asc, slot asc, then the keyring; see § BagSlot). In `EMPTY`, slots with `specialty == false` come first and `specialty == true` slots follow, each group in bag order (FR-014) |
| `visible` | boolean | false when `#slots == 0` (FR-014); this applies to `EMPTY` too, so with no empty slots of either kind it takes no room |

> **Amended by feature 003** (`specs/003-sort-bags-button/data-model.md` § Window sections,
> research R14): inside a category section, slots of general-purpose bags (`specialty ~= true`)
> come first and slots of specialty bags follow, each part in bag order. Before 003 a category
> section was in plain bag order. `PINNED` stays in bag order; `EMPTY` already had this order.

### Pinned items (FR-018, `Logic/Layout.lua`)

`ns.Layout.PINNED_ITEMS` is the one ordered list of pinned numeric item IDs, initially
`{ 6948 }` (Hearthstone). `Group(slots)` first takes every **occupied** slot whose
`facts.itemID` is in the list into a leading section with key `PINNED`: ordered by the item's
position in `PINNED_ITEMS`, then in bag order. These slots are removed from their category
section (each slot appears once), but their `category` field is untouched, so the bracket colour
stays that of the item's category (the Hearthstone stays MISC). The comparison is by numeric ID,
never by name. `PINNED` takes no room (`visible == false`) when no pinned item is carried. A
pinned item that is pending (class unknown) is still pinned, because its `itemID` is known from
the container info. Empty slots are never pinned.

Section order is therefore: `PINNED`, QUEST, EQUIPMENT, CONSUMABLE, CRAFTING, MISC, JUNK, `EMPTY`.

## Layout (pure, `Logic/Layout.lua`)

`Compute(sections, opts) → { positions = { [i] = {x,y} }, width, height, scale }`
with `opts = { columns, separateGroups, cell, gap, groupGap, padding, maxHeight }`, each optional:
`columns` defaults to `ColumnsFor(total slots, separateGroups)`, `separateGroups` to `false`, the
rest to `ns.Layout.DEFAULTS` (contracts/modules.md § `ns.Layout`).
`i` is the slot's index in the concatenation of `sections[k].slots` in section order.

- Sections are placed in order (`PINNED` first, `EMPTY` last); hidden sections are skipped. There
  are no headers (FR-014).
- **Flat (`separateGroups` false, the default, FR-017)**: the slots of all visible sections are
  laid out as one list, left to right, wrapping at `columns`. A group never starts a new row and
  there is no gap between groups, so a pinned item is simply the first slot of the grid.
- **Separated (`separateGroups` true)**: each visible section starts a new row and wraps at
  `columns`; the next section's first row is `groupGap` below the previous section's last row
  (instead of `gap`).
- Defaults (`ns.Layout.DEFAULTS`, UI units at UI scale 1, where the screen is 768 tall):
  `cell = 37` (the item button size), `gap = 2`, `groupGap = 6`, `padding = 8`,
  `maxWidth = 1000` (fits a 4:3 screen, 1024 wide), `maxHeight = 620` (leaves 148 of the 768
  for the title bar, footer and screen margin).
- `ColumnsFor(totalSlots, separateGroups)` returns the smallest column count from 8 up to
  `maxColumns = floor((maxWidth - 2·padding + gap) / (cell + gap))` (= 25) whose **worst-case**
  height fits `maxHeight`, or `maxColumns` if none does.
  - Flat: `rows = ceil(totalSlots / columns)`.
  - Separated: worst case is 8 sections (`PINNED` + 6 categories + `EMPTY`), seven holding 1 slot
    each and one holding the rest, so `rows = min(totalSlots, 7) + ceil(max(0, totalSlots - 7) / columns)`
    over `g = min(totalSlots, 8)` sections.
- `height = 2·padding + rows·cell + (rows − g)·gap + (g − 1)·groupGap`, where `rows` is the
  total row count over all visible sections and `g` the number of visible sections that start a
  new row: `g = 1` when flat (so the formula reads `2·padding + rows·cell + (rows − 1)·gap`),
  the number of visible sections when separated (the `PINNED` section counts as one). There is no other spacing. `rows = 0` gives
  `height = 2·padding`.
- `width = 2·padding + usedColumns·cell + (usedColumns − 1)·gap`, `usedColumns` being the widest
  row (at most `columns`).
- Example: 180 slots flat → 12 columns, 15 rows, height 16 + 555 + 28 = 599; separated → 25
  columns, worst case 14 rows over 8 groups, height 16 + 518 + 12 + 42 = 588; both fit
  `maxHeight` without scrolling (spec edge case).
- `scale = min(1, maxHeight / height)` is a fallback for bags larger than 36 slots only. The UI
  applies it with `BaggerFrame:SetScale()` out of combat. The saved window position is read
  with `GetPoint()` and restored with `SetPoint()` after the scale is set, so both use the
  frame's own scaled units.

## Free-slot count (runtime, `Inventory:FreeAndTotal`)

`free` is the number of empty BagSlots with `specialty == false`; `total` is the number of all
BagSlots with `specialty == false`. Specialty-bag slots and keyring slots are in neither number
(FR-005, FR-019).

## WindowSettings (persisted)

```lua
BaggerDB = {
  version = 2,
  chars = {
    ["<Realm>-<Character>"] = {
      position = { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -60, y = 120 },
      separateGroups = false,           -- nil until the player first clicks the toggle (FR-017)
    },
  },
}
```

| Field | Type | Rules |
|---|---|---|
| `version` | integer | `2` for this schema; `Migrate` sets it |
| `chars` | table keyed by `DB.CharKey(realm, name)` = `"Realm-Name"` | created empty by `Migrate` |
| `chars[key].position` | table or nil | nil until the player first moves the window |
| `chars[key].separateGroups` | boolean or nil | nil until the player first clicks the group button; nil and any non-boolean mean `false` (continuous grid) |
| `position.point`, `position.relativePoint` | string | one of `TOPLEFT`, `TOP`, `TOPRIGHT`, `LEFT`, `CENTER`, `RIGHT`, `BOTTOMLEFT`, `BOTTOM`, `BOTTOMRIGHT` |
| `position.x`, `position.y` | number | any finite number |

`DB.ValidPosition(pos)` is true only when every rule above holds; otherwise the caller uses
`DB.DEFAULT_POSITION` (`BOTTOMRIGHT`, `BOTTOMRIGHT`, -60, 120). Invalid values are never an
error (contracts/saved-variables.md § Rules).

`DB.ResolveSeparateGroups(entry)` is `true` only when `entry` is a table and
`entry.separateGroups == true`; every other value is `false` (never an error).

`DB.Migrate(db)` takes any older shape (including nil) and returns a v2 table without dropping
existing keys. The v1 → v2 step removes a `separateGroups` that is not a boolean from each
character entry; a v1 table has none, so a v1 character starts on the continuous grid.

## Money (runtime)

There is no stored entity. The display is a `SmallMoneyFrameTemplate` frame bound to `GetMoney()`.
