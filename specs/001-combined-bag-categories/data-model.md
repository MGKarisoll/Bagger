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
| 0 Consumable, 5 Reagent | CONSUMABLE |
| 2 Weapon, 4 Armor, 6 Projectile | EQUIPMENT |
| 7 Trade Goods, 9 Recipe | CRAFTING |
| 12 Quest | QUEST |
| 1, 3, 8, 10, 11, 13, 14, 15, and any unlisted class | MISC |

No subclass overrides are needed for this feature: every listed subclass follows its class. The
table still accepts `[classID] = { default = KEY, [subclassID] = KEY }`, so the defaults in the
spec's Assumptions can change without code edits.

**Validation**: the six keys are unique; precedence and order are each a permutation of 1–6;
colours are not within ΔE ≈ 20 of a quality colour (checked by a unit test with a simple RGB
distance).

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
3. `classID == nil` → MISC with `isPending = true`
4. class/subclass table lookup → its key
5. otherwise → MISC (FR-012b)

The function is deterministic and never raises, whatever the input (nil fields included).

## BagSlot (runtime, `Core`)

| Field | Type | Notes |
|---|---|---|
| `bag` | integer 0..NUM_BAG_SLOTS | carried bags only |
| `slot` | integer ≥ 1 | |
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

## CategorySection (runtime, `UI/Sections.lua`)

| Field | Type | Notes |
|---|---|---|
| `key` | category key or `"EMPTY"` | `EMPTY` is always last |
| `header` | FontString | text = localized name, coloured with the category colour; EMPTY header is uncoloured |
| `slots` | array of BagSlot | bag order kept (bag asc, slot asc) |
| `visible` | boolean | false when `#slots == 0` (FR-014) |

## Layout (pure, `Logic/Layout.lua`)

`Compute(sections, opts) → { positions = { [i] = {x,y} }, headers = { [key] = {x,y} }, width, height }`
with `opts = { columns, cell, gap, headerHeight, padding }` (contracts/modules.md § `ns.Layout`).
`i` is the slot's index in the concatenation of `sections[k].slots` in section order.

- Sections are placed in `order`; hidden sections are skipped.
- Each section starts a new row under its header and wraps at `columns`.
- `columns` is derived from the total slot count so that a full inventory (up to 5 × 36 slots)
  fits the default screen height without scrolling (spec edge case).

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

`DB.Migrate(db)` takes any older shape (including nil) and returns a v1 table without dropping
existing keys.

## Money (runtime)

There is no stored entity. The display is a `SmallMoneyFrameTemplate` frame bound to `GetMoney()`.
