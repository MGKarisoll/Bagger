# Contract: Internal Module Interfaces

All modules hang off the private addon table (`local _, ns = ...`). The only globals are
`BaggerFrame`, `BaggerDB`, `SLASH_BAGGER1` and the frame names the game requires (Principle V).

## Pure modules (no WoW API; unit-tested with busted)

### `ns.Categories`
```lua
ns.Categories.list            -- array of Category, sorted by display `order`
ns.Categories.byKey[key]      -- Category
ns.Categories.Lookup(classID, subclassID) -> key   -- table lookup; unknown → "MISC"
```

### `ns.Classifier`
```lua
ns.Classifier.Classify(facts) -> key, isPending
-- facts: { classID?, subclassID?, quality?, isQuestItem?, questID? }
-- Never errors. isPending is true whenever classID is nil.
-- Rules and precedence: data-model.md § Classification.
```

### `ns.Layout`
```lua
ns.Layout.Group(slots) -> sections   -- array ordered by display order; PINNED first, EMPTY last; hidden ones omitted
-- slots: BagSlot array already in bag order (carried bags asc, then the keyring); Group keeps that
-- order and never sorts by bag ID, whose keyring value is negative (data-model.md § BagSlot).
-- PINNED (FR-018): occupied slots whose facts.itemID is in ns.Layout.PINNED_ITEMS, ordered by the
-- item's index in that list, then bag order; removed from their category section; slot.category is
-- not changed (the Hearthstone keeps its MISC bracket colour). Numeric IDs only, never names.
-- Inside EMPTY: slots with specialty == false first, then specialty == true; bag order within each.
ns.Layout.PINNED_ITEMS        -- ordered array of pinned numeric item IDs; initially { 6948 } (Hearthstone)
ns.Layout.Compute(sections, opts) -> { positions = {[i]={x,y}}, width, height, scale }
-- opts: { columns, separateGroups, cell, gap, groupGap, padding, maxHeight }; each is optional.
-- separateGroups defaults to false (the default view): slots flow as one grid (no row break or gap between groups);
-- true: each visible section starts a new row, groupGap below the previous one (FR-017).
-- columns defaults to ColumnsFor(total slots in sections, separateGroups); the rest default to DEFAULTS.
-- positions[i]: i is the slot's index in the concatenation of sections[k].slots in section order
-- There are no header positions: the window shows no category names (FR-014).
ns.Layout.ColumnsFor(totalSlots, separateGroups) -> integer
ns.Layout.DEFAULTS            -- { cell = 37, gap = 2, groupGap = 6, padding = 8,
                              --   maxWidth = 1000, maxHeight = 620 }  (data-model.md § Layout)
```

### `ns.DB`
```lua
ns.DB.Migrate(db) -> db          -- nil or older version → current version (2); keeps unknown keys
ns.DB.CharKey(realm, name) -> "Realm-Name"
ns.DB.ValidPosition(pos) -> boolean   -- data-model.md § WindowSettings rules
ns.DB.ResolveSeparateGroups(entry) -> boolean   -- true only when entry.separateGroups == true
ns.DB.DEFAULT_POSITION               -- { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -60, y = 120 }
```

## API-bound modules

### `ns.Compat` (single place for build differences; R2–R4, R13)
```lua
ns.Compat.MaxBag() -> integer   -- NUM_BAG_SLOTS + (NUM_REAGENTBAG_SLOTS or 0), default 4; highest carried bag ID (4 1 on this client, so 5)
ns.Compat.KeyringBag() -> integer | nil   -- the keyring's bag ID on this client, or nil when there is no keyring
                              -- (FR-021, R14). Feature-checked: the numeric global KEYRING_CONTAINER when it
                              -- exists and the API slot count of it is > 0, else nil (no literal fallback;
                              -- it is -1 on this client, verified). Never hard-code the ID elsewhere.
ns.Compat.GetNumSlots(bag) -> integer   -- for KeyringBag() it is min(GetKeyRingSize(), API count) when
                              -- GetKeyRingSize is a function returning a positive number (8 here; the API
                              -- says 32, its maximum), else the API count; so callers need no special case
ns.Compat.GetSlotFacts(bag, slot) -> ItemFacts | nil
ns.Compat.GetCooldown(bag, slot) -> start, duration, enable
ns.Compat.GetBagFamily(bag) -> integer   -- 0 = general-purpose; 0 for the backpack, when the
                              -- client has no bag-family API, and when the API returns nil (R13).
                              -- Stays 0 for the keyring (verified); Inventory forces specialty for it (R14).
ns.Compat.HasContainerAPI, ns.Compat.HasInstantInfo, ns.Compat.HasQuestInfo, ns.Compat.HasBagFamily
                              -- booleans for diagnostics (/bagger debug)
```

### `ns.Inventory`
```lua
ns.Inventory.slots            -- BagSlot records keyed by (bag, slot); bags are 0..MaxBag() plus KeyringBag() when not nil
ns.Inventory.OrderedSlots() -> array of BagSlot   -- every slot in bag order: carried bags asc, then the keyring (data-model.md § BagSlot); input of Layout.Group
ns.Inventory.ScanBag(bag)     -- re-read one bag through ns.Compat
ns.Inventory.ScanAll()
ns.Inventory:FreeAndTotal() -> free, total   -- general-purpose bag slots only (FR-005)
```
Owns the BagSlot table and the dirty-bag set. The keyring bag is scanned like any bag (its BagSlots
always have `specialty = true`, R14), `BAG_UPDATE(bag)` for `KeyringBag()` marks it dirty, and a
change of the keyring's slot count is picked up on the next scan. Handles `BAG_UPDATE`, `BAG_UPDATE_DELAYED`,
`ITEM_LOCK_CHANGED`, `BAG_UPDATE_COOLDOWN`, `GET_ITEM_INFO_RECEIVED`, `QUEST_ACCEPTED` /
`QUEST_REMOVED` (if they exist; these refresh quest flags), `PLAYER_REGEN_ENABLED`. It calls
`ns.UI:Refresh(dirtySet)`, or `ns.UI:RefreshButtons(slots)` for cosmetic-only changes.

### `ns.UI`
```lua
ns.UI:Toggle() / :Show() / :Hide()
ns.UI:Refresh(dirty)          -- re-layout if not InCombatLockdown(), else set layoutPending
ns.UI:RefreshButtons(slots)   -- icon/count/lock/cooldown/brackets/specialty dimming only; combat-safe
ns.UI:UpdateMoney()
ns.UI:SetSeparateGroups(on)   -- store per character (BaggerDB.chars[key].separateGroups), update the
                              -- button state, then ns.UI:Refresh(); in combat the layout waits (FR-017)
ns.UI:ToggleSeparateGroups()  -- SetSeparateGroups(not current); called by the title-bar button
ns.UI.GetSeparateGroups() -> boolean   -- current choice, false when nothing is saved
ns.UI.lastRefreshMs           -- duration of the last full refresh, or nil (SC-002)
```

### `ns.ItemButtons`
```lua
ns.ItemButtons.Acquire(bag, slot) -> button   -- pooled; out of combat only. Holders exist for every carried bag
                                              -- and for KeyringBag() (SetID(bag), also when negative: VERIFY IN-GAME, R14);
                                              -- the pool also holds keyring-sized spare buttons and grows out of combat
ns.ItemButtons.Update(button, slotRecord)     -- icon/count/quality/lock/cooldown/brackets/specialty dimming; combat-safe
```

### `ns.Legend`
```lua
ns.Legend:Toggle()            -- show/hide the legend panel
```

### Bag hooks (in `UI/Frame.lua`, see contracts/ui-window.md)

The post-hook list of R5 is unchanged: `ToggleKeyRing` does not exist on this client (verified), so
it is not a hook target (the `type(_G[name]) == "function"` check records it as missing for
`/bagger debug` and ignores it). `ToggleBag`, `OpenBag` and `CloseBag` with `ns.Compat.KeyringBag()`
are bag triggers like any carried bag. Because the game's way of opening the keyring is not known,
the default `ContainerFrameN` whose bag ID is `KeyringBag()` is hidden after each hook and whenever
it is shown (`HookScript` `OnShow` on the existing frames), like the frames for bags 0..`MaxBag()`.
When `KeyringBag()` is nil nothing about the keyring is hooked or hidden.

## Slash command

`/bagger`: toggles the window. `/bagger debug`: prints the client build, the interface number,
which Compat paths are active, any bag functions that could not be hooked, and the last full
refresh time in ms, so the user can verify R1–R5, R13, R14 and SC-002 on their client. It also
prints the keyring bag ID returned by `ns.Compat.KeyringBag()` (or `none`) and its slot count.
