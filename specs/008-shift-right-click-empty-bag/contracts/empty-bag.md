# Contract: Empty a Bag

Module APIs added or amended by this feature. Extends 003 `contracts/sort.md` and 007
`contracts/bag-hover.md`; what is not named here stays as they say. Data shapes:
[../data-model.md](../data-model.md). Decisions: [../research.md](../research.md).

## `ns.Empty` (new, `Logic/Empty.lua`, pure)

```lua
ns.Empty.Count(slots, bag) -> occupied, total      -- total 0: no bag in that slot

ns.Empty.NextMoves(slots, bag, refused, knowsFamily) -> moves, reason
-- moves: {} or exactly one EmptyMove. reason: nil, "NOT_READY" or "LOCKED".
-- slots: ns.Inventory:OrderedSlots(). refused: set keyed by ns.Empty.RefusedKey, or nil.
-- knowsFamily: the client can report item families; when false a missing family counts as 0.
-- NOT_READY: an occupied slot of `bag` lacks a detail listed in research R4.
-- LOCKED: the next move's source or destination is locked.
-- Never errors on empty or malformed input.

ns.Empty.RefusedKey(itemID, bag, kind) -> string   -- kind "merge" or "free"; separate per kind

ns.Empty.Outcome(slots, move) -> "done" | "unchanged" | "partial" | "refused" | "changed"

ns.Empty.NewJob(bag, knowsFamily) -> job
```

## `ns.Sort` (amended, `Logic/Sort.lua`)

```lua
run:Start(slots, env, job)   -- job nil: a sort, unchanged. While WAITING it cancels, whatever `job` is.
run:OnTimeout(slots, env) -> action   -- NEW, called by the watchdog.
-- IDLE: wait. No job, or no move out: stop TIMEOUT.
-- With a job and a move out: start checks; a changed slot outside the move -> stop CHANGED; no slot
-- of the move locked and Outcome "unchanged" -> as run:OnRefused; else stop TIMEOUT.
```

With a job:

- the planner is `job.NextMoves(slots, refused)`; the limit is `job.stepFactor * sortable slots`;
- after the start checks, `env.spellWaiting` nil -> stop UNAVAILABLE, true -> stop SPELL. The same
  check runs whenever the planner returns a move or a reason (`LOCKED`, `NOT_READY`), before the
  action is returned; not when nothing is left to move (`done`);
- step 4 of the common step: `done` goes on, `refused` adds `job.RefusedKey(move)` to the refused
  set, drops the batch and goes on, `changed` stops with `CHANGED`, `unchanged` and `partial` wait;
- `run:OnRefused` always remembers `job.RefusedKey(move)` and plans on;
- when a refused move has been dropped (`run:OnRefused`, outcome `refused`, or `run:OnTimeout`) and the
  next plan is `LOCKED`, the action is `{ type = "wait", locked = true }` with a new token, so the wait
  has its own 3-second watchdog (FR-010); later plain waits do not arm it again.

Without a job `env.spellWaiting` is never read and no action, reason or order changes. `Sort.NextMoves`, `Less` and `Accepts` are untouched.

## `ns.Sorter` (amended, `Sorter.lua`)

```lua
ns.Sorter.Start()               -- unchanged: starts a sort, or cancels the active run of either kind
ns.Sorter.Empty(bag)            -- NEW; the only way an emptying begins
ns.Sorter.IsEmptying() -> boolean   -- NEW: a run is active and it is an emptying
```

`Empty(bag)`, in this order: total slots 0 -> return; a run is active -> cancel it, silent; occupied
slots 0 -> return; else `run:Start(slots, env, ns.Empty.NewJob(bag, ns.Compat.HasItemFamily))`.

- `env` gains `spellWaiting = ns.Compat.SpellWaiting()` for an emptying only; a sort's `env` keeps
  exactly its four fields.
- Messages: `ns.L["EMPTY_STOP_" .. reason]` for an emptying, `SORT_STOP_` for a sort; `CANCELLED`
  prints nothing. On `done` of an emptying: `ns.L.EMPTY_LEFT:format(n)` when `n > 0`.
- The watchdog performs the action of `run:OnTimeout(slots, env)`; a stale token still does nothing.
- `ns.Compat.PickupItem` and `ClearCursor` are still called from this file only.

## `ns.Compat` (amended, `Compat.lua`)

```lua
ns.Compat.OnlyShiftDown() -> boolean
-- IsShiftKeyDown() true and none of IsControlKeyDown, IsAltKeyDown, IsMetaKeyDown true.
-- A missing function counts as "not down"; without IsShiftKeyDown the answer is always false.

ns.Compat.SpellWaiting() -> true | false | nil
-- SpellIsTargeting(), else SpellCanTargetItem(), as a boolean; nil when the client has neither.
-- nil means "cannot tell": emptying is then unavailable (research R9).
```

## `ns.Hooks` decider and `ns.UI` (amended, `Logic/Hooks.lua`, `UI/Frame.lua`)

```lua
decider:Hold(now)        -- while now is the current tick, Apply returns `shown` and changes nothing
ns.UI.HoldWindow()       -- decider:Hold(GetTime())
```

`onHook` still hides the default container frames while held. The sort button's tooltip is
`EMPTY_CANCEL` when `ns.Sorter.IsEmptying()`, else as before.

## `ns.BagHover`, `ns.BagBar` (amended)

```lua
ns.BagHover.CanEmpty(source) -> boolean   -- source.bag is a number >= 1
```

`BagBar.Install` adds, for each found button with `CanEmpty(source)`,
`button:HookScript("PreClick", handler)` in its own `pcall`, so a failure leaves the hover working:

```text
handler(_, mouseButton):
  return unless mouseButton == "RightButton", ns.Compat.OnlyShiftDown() and the window is shown
  ns.UI.HoldWindow()
  ns.Sorter.Empty(source.bag)
```

The script may change to `OnMouseUp` by the outcome of gate G1; it then acts only while the button is
still under the mouse (research R1). By the outcome of gate G2, an `OnMouseDown` hook that remembers
a waiting spell may be added (quickstart §3). Never:
`RegisterForClicks`, `SetScript`, or any change to the button.

## Locale (new keys)

| Key | enUS | ruRU |
|---|---|---|
| `EMPTY_CANCEL` | Emptying a bag... Click to stop. | Сумка опустошается... Нажмите, чтобы остановить. |
| `EMPTY_LEFT` | Items that stayed behind in the bag: %d. | Осталось предметов в сумке: %d. |
| `EMPTY_STOP_COMBAT` | A bag cannot be emptied in combat. | Опустошить сумку в бою нельзя. |
| `EMPTY_STOP_COMBAT_STARTED` | Emptying the bag stopped: combat started. | Опустошение сумки остановлено: начался бой. |
| `EMPTY_STOP_CURSOR` | Could not empty the bag: an item is on the cursor. | Не удалось опустошить сумку: предмет на курсоре. |
| `EMPTY_STOP_SPELL` | Could not empty the bag: a spell or item effect is waiting for a target. | Не удалось опустошить сумку: заклинание или эффект предмета ожидает выбора цели. |
| `EMPTY_STOP_PLAYER` | Emptying the bag stopped: you moved an item. | Опустошение сумки остановлено: вы переместили предмет. |
| `EMPTY_STOP_CHANGED` | Emptying the bag stopped: the bag contents changed. | Опустошение сумки остановлено: содержимое сумок изменилось. |
| `EMPTY_STOP_WINDOW` | Emptying the bag stopped: the bag window was closed. | Опустошение сумки остановлено: окно сумок закрыто. |
| `EMPTY_STOP_INTERACTION` | Emptying the bag stopped: a vendor, bank, mail or trade window changed. | Опустошение сумки остановлено: открыто или закрыто окно торговца, банка, почты или обмена. |
| `EMPTY_STOP_NOT_READY` | Could not empty the bag: item data is still loading. Try again. | Не удалось опустошить сумку: данные предметов ещё загружаются. Повторите попытку. |
| `EMPTY_STOP_TIMEOUT` | Emptying the bag stopped: the game did not answer in time. | Опустошение сумки остановлено: игра не ответила вовремя. |
| `EMPTY_STOP_STUCK` | Emptying the bag stopped: it took more steps than expected. | Опустошение сумки остановлено: потребовалось больше шагов, чем ожидалось. |
| `EMPTY_STOP_UNAVAILABLE` | Could not empty the bag: moving items is not available. | Не удалось опустошить сумку: перемещение предметов недоступно. |

## Project files

- `Bagger.toc`: `Logic/Empty.lua` after `Logic/Sort.lua`.
- `.luacheckrc` `read_globals`: `IsShiftKeyDown`, `IsControlKeyDown`, `IsAltKeyDown`,
  `IsMetaKeyDown`, `SpellIsTargeting`, `SpellCanTargetItem`. No new global is written.
- Unchanged: `Inventory.lua`, `Core.lua` (no new login step or event), `Logic/DB.lua`,
  `Logic/Layout.lua`, `UI/ItemButtons.lua`, `UI/Legend.lua`, `UI/Skin.lua`, `UI/Money.lua`.
