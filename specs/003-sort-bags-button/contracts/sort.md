# Contract: Sorting Modules

Amends 001 `contracts/modules.md` and `contracts/ui-window.md`. Only the listed items are new or
changed. Decisions: [research.md](../research.md) R1-R15. Data shapes: [data-model.md](../data-model.md).

## `ns.Sort` (new, `Logic/Sort.lua`, pure: no WoW API; unit-tested)

```lua
ns.Sort.BATCH = 1
-- Most moves issued per settled update. Raised only after the in-game measurement and gate G9
-- (research R8); never above 8 (spec FR-010).

ns.Sort.Sortable(slot) -> boolean
-- true when slot.keyring is not true.

ns.Sort.Accepts(bagFamily, itemFamily) -> boolean
-- true when both are numbers and share a bit (arithmetic; no bit library). 0 or nil -> false.

ns.Sort.Less(a, b) -> boolean
-- Strict order of two occupied slots by the key in data-model.md § Sort order, components 1-7.
-- Uses ns.Layout.PINNED_ITEMS and ns.Categories; never a name or localized string.

ns.Sort.NextMoves(slots, maxMoves, refused) -> moves, reason
-- refused (optional): set keyed by ns.Sort.RefusedKey(itemID, bag); no stow or cross-region merge
-- is planned for a pair in it (data-model.md § Move).
-- slots: BagSlot array in bag order (ns.Inventory:OrderedSlots()); non-sortable slots are ignored.
-- Regions, accept rule and planning order: data-model.md § Sortable slot and regions, § Move.
-- moves: array (possibly empty) of { kind = "merge" | "stow" | "place", fromBag, fromSlot, toBag,
-- toSlot }, at most maxMoves (default 1), no slot used twice.
-- {}, nil           the bags are sorted.
-- {}, "NOT_READY"   an occupied sortable slot is not ready (data-model.md § Sortable slot).
-- {}, "LOCKED"      the next move needs a slot whose facts.locked is true (caller waits).
-- Never errors on empty or malformed input; never returns a move with from == to, a move out of
-- a specialty bag, or a move into a bag that does not accept the item. The result depends only on
-- the slots given: no state is kept between calls.

ns.Sort.RefusedKey(itemID, bag) -> string

ns.Sort.NewRun() -> run
-- Pure state machine; the caller performs the returned action.
-- Actions: { type = "move", moves = moves } | { type = "wait" } | { type = "done" }
--          | { type = "stop", reason = <stop reason> }
-- env: { inCombat = boolean, cursorBusy = boolean, canMove = boolean, windowShown = boolean }

run:Start(slots, env) -> action
-- From IDLE. While WAITING it is a cancel: returns run:Stop("CANCELLED").
-- Order of checks: canMove (UNAVAILABLE), inCombat (COMBAT), cursorBusy (CURSOR),
-- windowShown (WINDOW), then NextMoves(slots, ns.Sort.BATCH): moves -> "move" (the run is
-- WAITING and has recorded the batch and every sortable slot's content BEFORE it returns, so
-- lock events raised by the caller's own pickups are recognised); NOT_READY -> stop; LOCKED ->
-- wait (WAITING with an empty batch, contents recorded as for a batch); nothing -> done.
run:OnSettled(slots, env) -> action
-- Bags were rescanned. Marks the batch as settled, then calls the common step below.
-- Returns { type = "wait" } when the run is IDLE.
run:OnLock(slots, env, bag, slot, locked) -> action
-- slot == nil (equipped gear), or locked == true on a slot outside the current batch -> stop
-- PLAYER. Otherwise the common step below. Returns { type = "wait" } when the run is IDLE.
--
-- Common step, in this order:
--   1. the Start checks (UNAVAILABLE, COMBAT, CURSOR, WINDOW);
--   2. a batch is out and (not yet settled, or one of its slots is locked) -> wait;
--   3. a sortable slot outside the batch differs from the recorded content -> stop CHANGED;
--   4. a batch is out and none of its slots changed -> stop STUCK;
--   5. steps reached the limit -> stop STUCK;
--   6. NextMoves: moves -> "move"; NOT_READY -> stop; LOCKED -> wait (empty batch); none -> done.
run:OnRefused(slots, env, move) -> action
-- The caller's pickup pair for `move` was refused and the item is back in its slot. If the move
-- went into a specialty bag (kind "stow", or "merge" with a different destination region): adds
-- the pair to the run's refused set, drops the current batch and runs steps 1, 5 and 6 of the
-- common step (NextMoves now gets the refused set). Any other move: run:Stop("STUCK").
run:Stop(reason) -> action
-- Also empties the refused set.
-- WAITING -> IDLE, returns { type = "stop", reason = reason }; IDLE -> { type = "wait" }.
run:IsActive() -> boolean
run.token   -- number; changes on every Start, issued move and stop
```

## `ns.Sorter` (new, `Sorter.lua`, WoW-facing)

```lua
ns.Sorter.Start()          -- the button's click handler; the only way a run begins. While a
                           -- run is active the click cancels it instead (no message).
ns.Sorter.Stop(reason)     -- ends the active run, prints the reason's message; no-op when idle
ns.Sorter.IsActive() -> boolean
ns.Sorter.OnBagsSettled()  -- called by ns.Inventory at the end of a Flush that rescanned a bag
ns.Sorter.OnLockChanged(bag, slot)  -- called by ns.Inventory after it re-read the slot; slot may
                           -- be nil (the event came for equipped gear). The lock state passed
                           -- to the run is the record's facts.locked (false for an empty slot).
ns.Sorter.RegisterEvents() -- Core login step, after Inventory.RegisterEvents
```

- Performs a `move` action, for each move in order, as `ns.Compat.PickupItem(fromBag, fromSlot)`
  then `ns.Compat.PickupItem(toBag, toSlot)` in the same call. After each pair it checks
  `ns.Compat.CursorBusy()`: if true, the game refused the drop, so it calls
  `ns.Compat.ClearCursor()` once, issues no further move of the batch and performs the action
  returned by `run:OnRefused(slots, env, move)`: carry on without that item for a refused move
  into a specialty bag, else stop with `STUCK` (research R10, R13).
- After a `move`, and after a `wait` that follows `LOCKED`, arms one `C_Timer.After(3, ...)`
  watchdog carrying `run.token` (stale token: no-op; fresh: `Stop("TIMEOUT")`).
- `env` is built fresh for every call into the run: `InCombatLockdown()`, `ns.Compat.CursorBusy()`,
  `ns.Compat.PickupItem ~= nil`, `BaggerFrame:IsShown()`; `slots` is `ns.Inventory:OrderedSlots()`.
- Events (own frame): `PLAYER_REGEN_DISABLED` -> `Stop("COMBAT_STARTED")`; `MERCHANT_SHOW`,
  `MERCHANT_CLOSED`, `BANKFRAME_OPENED`, `BANKFRAME_CLOSED`, `MAIL_SHOW`, `MAIL_CLOSED`,
  `TRADE_SHOW`, `TRADE_CLOSED` -> `Stop("INTERACTION")`, each registered under `pcall`.
- `BaggerFrame` `OnHide` -> `Stop("WINDOW")`.
- Never clears a cursor the player filled (the only `ClearCursor` is the one above), never uses
  `OnUpdate`, never touches a secure frame, never hooks or replaces a Blizzard function.
- `OnBagsSettled` and `OnLockChanged` return at once when no run is active, before `slots` or
  `env` are built: `ns.Inventory` calls them on every bag event during normal play (Principle IV).
- After every state change calls `ns.UI.UpdateSortButton()`.
- Messages: `done` and `CANCELLED` print nothing; every other stop reason prints `ns.L["SORT_STOP_" .. reason]` once,
  with the addon's chat prefix (`ns.Core.Say`, newly exported from `Core.lua`).

## `ns.Compat` (amended)

```lua
ns.Compat.PickupItem          -- function(bag, slot) or nil: C_Container.PickupContainerItem,
                              -- else PickupContainerItem; resolved at call time like the rest
ns.Compat.HasPickup           -- diagnostic flag (shown by /bagger debug)
ns.Compat.CursorBusy() -> boolean   -- CursorHasItem(), else GetCursorInfo() ~= nil, else false
ns.Compat.ClearCursor()       -- calls the global ClearCursor when it exists; else does nothing
-- GetSlotFacts result gains maxStack (number or nil): 8th return of GetItemInfo(link or itemID),
-- and itemFamily (number or nil): C_Item.GetItemFamily(itemID or link) when that function
-- exists, else the global GetItemFamily, else nil. Only the C_Item form exists on this client
-- (gate G7). The call returns nil until the item is loaded.
-- quality: unchanged when the container API gives a number >= 0; else the 3rd return of the
-- same GetItemInfo call; else nil. GetItemInfo is still called once per occupied slot per scan.
-- isReagent (boolean, T038): true when the 17th return of that same GetItemInfo call is true.
ns.Compat.IsReagentBag(bag) -> boolean   -- T038: true for NUM_BAG_SLOTS < bag <= MaxBag() when
                              -- NUM_REAGENTBAG_SLOTS is a number; false otherwise. Inventory
                              -- sets rec.reagentBag from it and counts such a bag as specialty.
                              -- ns.Sort lets an item into a reagent bag only when
                              -- facts.isReagent == true (the bag's family is 0 on this client).
ns.Compat.HasItemFamily       -- diagnostic flag (shown by /bagger debug): true when either
                              -- form of GetItemFamily exists
ns.Compat.HasAtlas(name) -> boolean   -- true when C_Texture.GetAtlasInfo exists and returns
                              -- info for `name`; false otherwise. Never errors.
```

`ns.Compat.PickupItem` is the only item-moving call in the addon and `ns.Sorter` its only caller.
`ns.Compat.ClearCursor` has the same single caller.

## `ns.Inventory` (amended)

```lua
-- BagSlot gains family (number): ns.Compat.GetBagFamily(bag), 0 for general-purpose bags and the
-- keyring. Set in ScanBag next to specialty.
-- Flush(): after rescanning and requesting the refresh, calls ns.Sorter.OnBagsSettled() (nil-safe).
-- Not called when Flush returns early because no bag was dirty.
-- OnEvent ITEM_LOCK_CHANGED: after its own work, calls ns.Sorter.OnLockChanged(bag, slot) (nil-safe).
```

## `ns.Layout` (amended, `Logic/Layout.lua`, research R14)

```lua
-- Group(slots): inside each category section, slots with specialty ~= true come first, then
-- slots with specialty == true, each part in input (bag) order. PINNED, EMPTY and KEYRING
-- sections, section order and every other rule are unchanged.
```

## `ns.UI` (amended, `UI/Frame.lua`)

```lua
ns.UI.BuildSortButton(parent, groupsButton) -> button   -- stored as BaggerFrame.sortButton
ns.UI.UpdateSortButton()   -- busy look while ns.Sorter.IsActive(): highlight locked, and the
                           -- icon desaturated when the button has one (the text fallback has
                           -- none); the button stays enabled (click = cancel)
```

- Position: 20x20, `RIGHT` anchored to the groups button's `LEFT`.
- Art: atlas `bags-button-autosort-up` when the button has `SetNormalAtlas` and
  `ns.Compat.HasAtlas("bags-button-autosort-up")` is true; else the fallback art, one constant in
  `UI/Frame.lua` set from gate G3: the texture `Interface\Icons\INV_Pet_Broom` if G3 showed it,
  else the text title button with `ns.L.SORT_BUTTON` (the value until G3 is run). `UI/Frame.lua`
  calls no texture-lookup API itself.
- Tooltip: `ns.L.SORT`, or `ns.L.SORT_CANCEL` while a run is active. Click: `ns.Sorter.Start()`.

## Locale (new keys, enUS / ruRU)

| Key | enUS | ruRU |
|-----|------|------|
| `SORT` | Sort bags | Сортировать сумки |
| `SORT_BUTTON` | S | С |
| `SORT_CANCEL` | Sorting... Click to stop. | Идёт сортировка... Нажмите, чтобы остановить. |
| `SORT_STOP_COMBAT` | Sorting is not possible in combat. | Сортировка невозможна в бою. |
| `SORT_STOP_COMBAT_STARTED` | Sorting stopped: combat started. | Сортировка остановлена: начался бой. |
| `SORT_STOP_CURSOR` | Sorting stopped: an item is on the cursor. | Сортировка остановлена: предмет на курсоре. |
| `SORT_STOP_PLAYER` | Sorting stopped: you moved an item. | Сортировка остановлена: вы переместили предмет. |
| `SORT_STOP_CHANGED` | Sorting stopped: the bag contents changed. | Сортировка остановлена: содержимое сумок изменилось. |
| `SORT_STOP_WINDOW` | Sorting stopped: the bag window was closed. | Сортировка остановлена: окно сумок закрыто. |
| `SORT_STOP_INTERACTION` | Sorting stopped: a vendor, bank, mail or trade window changed. | Сортировка остановлена: открыто или закрыто окно торговца, банка, почты или обмена. |
| `SORT_STOP_NOT_READY` | Sorting stopped: item data is still loading. Try again. | Сортировка остановлена: данные предметов ещё загружаются. Повторите попытку. |
| `SORT_STOP_TIMEOUT` | Sorting stopped: the game did not answer in time. | Сортировка остановлена: игра не ответила вовремя. |
| `SORT_STOP_STUCK` | Sorting stopped: an item could not be moved. | Сортировка остановлена: предмет не удалось переместить. |
| `SORT_STOP_UNAVAILABLE` | Sorting is not available on this client. | Сортировка недоступна в этом клиенте. |

## Unchanged

`ns.DB` and SavedVariables (schema 2), `ns.Categories`, `ns.Classifier`, `ns.ItemButtons`,
`ns.Legend`, `ns.Money`, bag hooks, slash commands, globals (the button is a field of
`BaggerFrame`, not a named frame).
