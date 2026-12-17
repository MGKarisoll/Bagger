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
| `labelKey` | string | Locale key for the section header and legend |

The class table maps classID to a category key, for classes that map as a whole:

| classID | Category |
|---|---|
| 0 Consumable | CONSUMABLE |
| 2 Weapon, 4 Armor, 6 Projectile | EQUIPMENT |
| 7 Trade Goods, 9 Recipe | CRAFTING |
| 12 Quest | QUEST |
| 1, 3, 5 Reagent, 8, 10, 11, 13, 14, 15, and any unlisted class | MISC |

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

A slot whose `classID` is nil is **pending** (FR-011).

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
| `bag` | integer 0..`ns.Compat.MaxBag()` | carried bags only (backpack, 4 bag slots, reagent bag slot 5; see research.md) |
| `slot` | integer ≥ 1 | |
| `specialty` | boolean | true when the slot's bag accepts only certain items (`ns.Compat.GetBagFamily(bag) ~= 0`); always false for the backpack; re-read on every `ScanBag` (research R13) |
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

## CategorySection (built by `Logic/Layout.lua` `Group`; headers drawn by `UI/Sections.lua`)

| Field | Type | Notes |
|---|---|---|
| `key` | category key or `"EMPTY"` | `EMPTY` is always last |
| `header` | FontString | text = localized name, coloured with the category colour; EMPTY header is uncoloured |
| `slots` | array of BagSlot | bag order kept (bag asc, slot asc). In `EMPTY`, slots with `specialty == false` come first and `specialty == true` slots follow, each group in bag order (FR-014) |
| `visible` | boolean | false when `#slots == 0` (FR-014); this applies to `EMPTY` too, so with no empty slots of either kind (general-purpose or specialty) the Empty area and its header are hidden |

## Layout (pure, `Logic/Layout.lua`)

`Compute(sections, opts) → { positions = { [i] = {x,y} }, headers = { [key] = {x,y} }, width, height, scale }`
with `opts = { columns, cell, gap, headerHeight, padding, maxHeight }`, each optional: `columns`
defaults to `ColumnsFor(total slots)`, the rest to `ns.Layout.DEFAULTS` (contracts/modules.md §
`ns.Layout`).
`i` is the slot's index in the concatenation of `sections[k].slots` in section order.

- Sections are placed in `order`; hidden sections are skipped.
- Each section starts a new row under its header and wraps at `columns`.
- Defaults (`ns.Layout.DEFAULTS`, UI units at UI scale 1, where the screen is 768 tall):
  `cell = 37` (the item button size), `gap = 2`, `headerHeight = 14`, `padding = 8`,
  `maxWidth = 1000` (fits a 4:3 screen, 1024 wide), `maxHeight = 620` (leaves 148 of the 768
  for the title bar, footer and screen margin).
- `ColumnsFor(totalSlots)` returns the smallest column count from 8 up to
  `maxColumns = floor((maxWidth - 2·padding + gap) / (cell + gap))` (= 25) whose **worst-case**
  height fits `maxHeight`, or `maxColumns` if none does. Worst case: 7 sections (6 categories +
  EMPTY), six holding 1 slot each and one holding the rest, so
  `rows = min(totalSlots, 6) + ceil(max(0, totalSlots - 6) / columns)`.
- `height = 2·padding + headers·headerHeight + rows·cell + (rows − 1)·gap`, where `headers` is
  the number of visible sections and `rows` is the total row count over all of them; there is no
  other spacing.
- For 180 slots at 25 columns the worst case is 13 rows, height = 619, so a full inventory of
  36-slot bags fits at the default scale without scrolling (spec edge case).
- `scale = min(1, maxHeight / height)` is a fallback for bags larger than 36 slots only. The UI
  applies it with `BaggerFrame:SetScale()` out of combat. The saved window position is read
  with `GetPoint()` and restored with `SetPoint()` after the scale is set, so both use the
  frame's own scaled units.

## Free-slot count (runtime, `Inventory:FreeAndTotal`)

`free` is the number of empty BagSlots with `specialty == false`; `total` is the number of all
BagSlots with `specialty == false`. Specialty-bag slots are in neither number (FR-005).

## WindowSettings (persisted)

```lua
BaggerDB = {
  version = 1,
  chars = {
    ["<Realm>-<Character>"] = {
      position = { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -60, y = 120 },
    },
  },
}
```

| Field | Type | Rules |
|---|---|---|
| `version` | integer | `1` for this schema; `Migrate` sets it |
| `chars` | table keyed by `DB.CharKey(realm, name)` = `"Realm-Name"` | created empty by `Migrate` |
| `chars[key].position` | table or nil | nil until the player first moves the window |
| `position.point`, `position.relativePoint` | string | one of `TOPLEFT`, `TOP`, `TOPRIGHT`, `LEFT`, `CENTER`, `RIGHT`, `BOTTOMLEFT`, `BOTTOM`, `BOTTOMRIGHT` |
| `position.x`, `position.y` | number | any finite number |

`DB.ValidPosition(pos)` is true only when every rule above holds; otherwise the caller uses
`DB.DEFAULT_POSITION` (`BOTTOMRIGHT`, `BOTTOMRIGHT`, -60, 120). Invalid values are never an
error (contracts/saved-variables.md § Rules).

`DB.Migrate(db)` takes any older shape (including nil) and returns a v1 table without dropping
existing keys.

## Money (runtime)

There is no stored entity. The display is a `SmallMoneyFrameTemplate` frame bound to `GetMoney()`.
