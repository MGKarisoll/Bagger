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
ns.Layout.Group(slots) -> sections   -- array ordered by display order; EMPTY last; hidden ones omitted
-- Inside EMPTY: slots with specialty == false first, then specialty == true; bag order within each.
ns.Layout.Compute(sections, opts) -> { positions = {[i]={x,y}}, width, height, scale }
-- opts: { columns, separateGroups, cell, gap, groupGap, padding, maxHeight }; each is optional.
-- separateGroups defaults to false: slots flow as one grid (no row break or gap between groups);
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
ns.Compat.GetNumSlots(bag) -> integer
ns.Compat.GetSlotFacts(bag, slot) -> ItemFacts | nil
ns.Compat.GetCooldown(bag, slot) -> start, duration, enable
ns.Compat.GetBagFamily(bag) -> integer   -- 0 = general-purpose; 0 for the backpack, when the
                              -- client has no bag-family API, and when the API returns nil (R13)
ns.Compat.HasContainerAPI, ns.Compat.HasInstantInfo, ns.Compat.HasQuestInfo, ns.Compat.HasBagFamily
                              -- booleans for diagnostics (/bagger debug)
```

### `ns.Inventory`
```lua
ns.Inventory.slots            -- BagSlot records keyed by (bag, slot)
ns.Inventory.ScanBag(bag)     -- re-read one bag through ns.Compat
ns.Inventory.ScanAll()
ns.Inventory:FreeAndTotal() -> free, total   -- general-purpose bag slots only (FR-005)
```
Owns the BagSlot table and the dirty-bag set. Handles `BAG_UPDATE`, `BAG_UPDATE_DELAYED`,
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
ns.ItemButtons.Acquire(bag, slot) -> button   -- pooled; out of combat only
ns.ItemButtons.Update(button, slotRecord)     -- icon/count/quality/lock/cooldown/brackets/specialty dimming; combat-safe
```

### `ns.Legend`
```lua
ns.Legend:Toggle()            -- show/hide the legend panel
```

## Slash command

`/bagger`: toggles the window. `/bagger debug`: prints the client build, the interface number,
which Compat paths are active, any bag functions that could not be hooked, and the last full
refresh time in ms, so the user can verify R1–R5, R13 and SC-002 on their client.
