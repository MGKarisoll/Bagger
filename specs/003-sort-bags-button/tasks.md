---

description: "Task list for 003-sort-bags-button"
---

# Tasks: Sort Bags Button

**Input**: Design documents from `/specs/003-sort-bags-button/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R15), data-model.md, contracts/sort.md, quickstart.md (gates G1-G9, checklist S1-S21)

**Task IDs**: T037 was added after the analysis of 2026-12-19 and sits in Phase 3 before T016; IDs
are not renumbered because each has a ticket.

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. Tests are written before
the code they cover and must fail first. `Sorter.lua` calls the client but is unit-tested with
stubs (`tests/unit/sorter_spec.lua`, as `inventory_spec.lua` and `core_spec.lua` do), because its
timeout and refused-move paths cannot be produced in game. `UI/Frame.lua` has no unit tests: it is
covered by the in-game checklist.

**Organization**: Grouped by user story. Paths are relative to the repository root (the addon folder).
No setup phase: the project, tooling and test harness exist from feature 001. Run `luacheck .` and
`busted` after every Lua change (CLAUDE.md).

**HARD STOP**: T001 and T002 (gates G1 and G2) are run by the user in game. No other task may start
before both have passed. If either fails, stop and return to the user: the spec has to be revisited
(spec.md § Assumptions).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: US1, US2, US3 or US4 (spec.md). Phase 6 (specialty bags) comes from the
  clarifications, not from one story, and carries no story label.

---

## Phase 1: Client API Gates (in game, needs the user)

**Purpose**: Find out whether the client lets an addon move several items after one click, and
which fallbacks apply. Nothing here needs the addon to be changed.

- [x] T001 Gate G1 (HARD STOP, needs the user): ask the user to type the G1 `/run` line of `specs/003-sort-bags-button/quickstart.md` §3 in game and paste the output; record it with the date in `specs/003-sort-bags-button/research.md` under a new section "Gate results". Pass: at least one of the two pickup functions is a function, at least one of `CursorHasItem` / `GetCursorInfo` is a function, and `ClearCursor` is a function. If neither pickup function exists: stop, sorting cannot be built; report to the user and start no other task. If only a cursor function or `ClearCursor` is missing: record which, and raise it with the user before T007
- [x] T002 Gate G2 (HARD STOP, needs the user): ask the user to set up the four backpack slots and type the G2 `/run` line of `specs/003-sort-bags-button/quickstart.md` §3, then paste the output and say what moved; record it in `specs/003-sort-bags-button/research.md` § "Gate results". Pass: prints `nil`, slots 1-2 swap at once and slots 3-4 swap a second later, no "action blocked" message. If the second pair does not move or an "action blocked" message appears: stop, the client allows one move per click; report to the user (the spec must be revisited) and start no other task. If only the print differs: record what it printed and raise it with the user before T021. Depends on T001
- [x] T003 Gates G3-G8 (needs the user; these pick fallbacks and do not block unless stated): ask the user to run G3, G4, G5, G6, G7 (skip without a specialty bag) and G8 of `specs/003-sort-bags-button/quickstart.md` §3 and paste the results; record each in `specs/003-sort-bags-button/research.md` § "Gate results" with the decision it leads to: G3 the button art for T018 (atlas, else the broom texture, else the text button); G4 the event names that printed `false` (T022 skips them); G5 the stack-size source (if it does not give the real stack size: stop before T006 and raise with the user, because `facts.maxStack` is needed from the first sort on); G6 what a full stack dropped on a partial stack does (research R3); G7 whether items are stowed into specialty bags (if not: nothing is stowed, bags are still sorted inside); G8 whether `ClearCursor` returns a picked-up item (if not: stop before T021 and raise with the user, research R13). Depends on T002

**Checkpoint**: G1 and G2 passed and are recorded. Only now may Phase 2 start (T006 and T007 also wait for the G5 result of T003).

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Tooling entries, strings, the client shim and the scan data every story builds on.

**CRITICAL**: No user story work can begin until this phase is complete.

- [x] T004 [P] In `.luacheckrc` add `"Sorter.lua"` to the addon file list and the new `read_globals`: `PickupContainerItem`, `CursorHasItem`, `GetCursorInfo`, `ClearCursor`, `GetItemFamily`, `C_Item`, `C_Texture`, `GetAtlasInfo` (plan.md § Source Code). Depends on T002
- [x] T005 [P] Add the locale keys of `specs/003-sort-bags-button/contracts/sort.md` § Locale to `Locale/enUS.lua` and `Locale/ruRU.lua`, with exactly the texts of that table: `SORT`, `SORT_BUTTON`, `SORT_CANCEL`, and `SORT_STOP_COMBAT`, `_COMBAT_STARTED`, `_CURSOR`, `_PLAYER`, `_CHANGED`, `_WINDOW`, `_INTERACTION`, `_NOT_READY`, `_TIMEOUT`, `_STUCK`, `_UNAVAILABLE` (one key per stop reason of `data-model.md` § Sort run except `CANCELLED`, which has no message; `SORT_STOP_COMBAT` and `SORT_STOP_COMBAT_STARTED` are different texts, FR-012). Depends on T002
- [x] T006 [P] Write `tests/unit/compat_pickup_spec.lua` (must fail first) per `specs/003-sort-bags-button/quickstart.md` §1 "Compat": `PickupItem` prefers `C_Container.PickupContainerItem`, falls back to the global, is nil without both; `HasPickup` and `HasItemFamily` flags; `CursorBusy` uses `CursorHasItem`, else `GetCursorInfo() ~= nil`, else false; `ClearCursor` calls the global and is nil-safe without it; `HasAtlas` is false without `C_Texture`, false for an unknown name, true for a known one, and never errors; `GetSlotFacts` returns `maxStack` (8th return of `GetItemInfo`, nil when not loaded) and `itemFamily` (from `C_Item.GetItemFamily` when it exists, else the global `GetItemFamily`, nil without both, and nil when the call returns nil; gate G7 found only the `C_Item` form on this client); quality comes from `GetItemInfo` only when the container API gives none or a negative one; `GetItemInfo` is called once per occupied slot. Depends on T003 (G5 result)
- [x] T007 Implement the `ns.Compat` additions in `Compat.lua` per `specs/003-sort-bags-button/contracts/sort.md` § `ns.Compat`: `PickupItem`, `HasPickup`, `CursorBusy`, `ClearCursor`, `HasItemFamily`, `HasAtlas`, and in `GetSlotFacts` the fields `data-model.md` BagSlot facts.maxStack, BagSlot facts.itemFamily and the amended BagSlot facts.quality. The pickup and clear-cursor calls exist in this file only. Makes T006 pass. Depends on T004, T006
- [x] T008 [P] Extend `tests/unit/inventory_spec.lua` (must fail first): every record has `family` (`data-model.md` BagSlot.family: the bag's family, 0 for general-purpose bags and the keyring); `Flush` calls `ns.Sorter.OnBagsSettled()` after the refresh request only when it rescanned a bag, not when it returns early; `ITEM_LOCK_CHANGED` calls `ns.Sorter.OnLockChanged(bag, slot)` after the slot was re-read, also with a nil slot; both are nil-safe when `ns.Sorter` is absent. Depends on T002
- [x] T009 Implement in `Inventory.lua` per `specs/003-sort-bags-button/contracts/sort.md` § `ns.Inventory`: `rec.family` in `ScanBag` next to `specialty` (`data-model.md` BagSlot.family), and the two nil-safe notifications to `ns.Sorter`. Makes T008 pass. Depends on T008
- [x] T010 In `Core.lua` export the chat-prefix print as `ns.Core.Say` and add `HasPickup` and `HasItemFamily` to the Compat flags line of `/bagger debug` (contracts/sort.md § `ns.Sorter` messages; quickstart S19); add the matching cases to `tests/unit/core_spec.lua` first. Depends on T007

**Checkpoint**: `luacheck .` and `busted` pass; the game behaves exactly as before (nothing calls the new code yet).

---

## Phase 3: User Story 1 - Sort the bags with one click (Priority: P1) MVP

**Goal**: A title-bar button with the default clean-up icon; one click moves the items into
Hearthstone, categories in the window's order, empty slots last; a second click during a run
cancels it (FR-001..FR-006, FR-013, FR-014, SC-001, SC-004).

**Independent Test**: Scatter items of several categories, click the button: bags end in the
defined order with every item still present; a second click moves nothing (quickstart S1-S4, S7, S17).

### Tests for User Story 1 (write first, they must fail)

- [x] T011 [US1] Create `tests/unit/sort_spec.lua` with the first cases: `Sort.BATCH == 1`; `Sort.Sortable` is false only for `keyring == true`; `Sort.Less` by components 1, 2 and 8 of `data-model.md` § Sort order: pinned items first in `ns.Layout.PINNED_ITEMS` order, then `ns.Categories` display order (Quest, Equipment, Consumables, Crafting, Miscellaneous, Junk), an unknown category counts as MISC, bag order only as the final tie-break; `Less` is a strict order (never `Less(a, a)`). Depends on Phase 2
- [x] T012 [US1] In `tests/unit/sort_spec.lua` add `Sort.NextMoves` cases for placing (`data-model.md` § Move, Move.kind `"place"`; § Sortable slot and regions): sorted bags give `{}, nil`; the first slot that differs from its target is fixed from the first later slot holding that content; empty slots end last; completely full bags are sorted by exchanges; two identical stacks are never exchanged; keyring slots are never in a move; a specialty bag is its own region, sorted inside, and no move leaves it or enters it from another region; an occupied slot without quality, class ID, subclass ID or `maxStack` gives `{}, "NOT_READY"` (also a quest item with no class ID); a move that needs a slot with `facts.locked` gives `{}, "LOCKED"`; `maxMoves` defaults to 1, a batch never uses a slot twice and never exceeds `maxMoves`; no move has from == to; empty or malformed input does not error; the result does not depend on earlier calls; repeated application on a simulated bag (batch sizes 1 and 4) always ends, keeps every item total and ends in the target order (SC-002, SC-004). Depends on T011 (same file)
- [x] T013 [US1] In `tests/unit/sort_spec.lua` add `Sort.NewRun` cases for the normal path (`data-model.md` § Sort run, Sort run.state, Sort run.token): `Start` checks in the order `canMove` (UNAVAILABLE), `inCombat` (COMBAT), `cursorBusy` (CURSOR), `windowShown` (WINDOW); a `Start` with moves returns `move` and the run is WAITING with the batch and all sortable contents recorded before it returns; nothing to move returns `done` and stays IDLE; the run goes on only after both `OnSettled` and the unlock of the batch's slots, in either order; it issues moves until `done` without further input (SC-001); `Start` while WAITING returns stop `CANCELLED` and starts nothing (FR-013); the next `Start` begins a new run; `Stop`, `OnSettled` and `OnLock` from IDLE return `wait`; `IsActive`; `token` changes on every start, issued move and stop. Depends on T012 (same file)

### Implementation for User Story 1

- [x] T014 [US1] Create `Logic/Sort.lua` (pure, no WoW API) per `specs/003-sort-bags-button/contracts/sort.md` § `ns.Sort`: `BATCH = 1`, `Sortable`, `Less` with components 1, 2 and 8 of `data-model.md` § Sort order, the regions and the ready rule of `data-model.md` § Sortable slot and regions, and `NextMoves(slots, maxMoves)` for `data-model.md` Move.kind `"place"` (general region first, then each specialty bag in bag order), with `NOT_READY`, `LOCKED` and the batch rule. Makes T011 and T012 pass. Depends on T012
- [x] T015 [US1] In `Logic/Sort.lua` add `Sort.NewRun` per contracts/sort.md: `Start` (checks, then plan), `OnSettled`, `OnLock`, `Stop`, `IsActive`, `token`, with `data-model.md` Sort run.state, Sort run.moves, Sort run.settled, Sort run.beforeID / beforeCount, Sort run.steps and Sort run.token; continue only when the batch is settled and unlocked; a click while WAITING cancels. Makes T013 pass. Depends on T013, T014
- [x] T037 [US1] Write `tests/unit/sorter_spec.lua` (must fail first) for `Sorter.lua`, loaded with the real `Logic/Sort.lua` and stubs for `ns.Compat` (`PickupItem`, `CursorBusy`, `ClearCursor`), `ns.Inventory:OrderedSlots`, `ns.Core.Say`, `ns.L`, `ns.UI.UpdateSortButton`, `InCombatLockdown`, `C_Timer.After` and `BaggerFrame` (contracts/sort.md § `ns.Sorter`): `Start` performs each move as a pickup of the `from` slot then the `to` slot, in order, and nothing else; `Start` while a run is active cancels it and prints nothing; `done` and `CANCELLED` print nothing, every other stop reason prints `ns.L["SORT_STOP_" .. reason]` exactly once through `ns.Core.Say`; `Stop` when idle does nothing; `IsActive`; `OnBagsSettled` and `OnLockChanged` return at once when no run is active and do not call `OrderedSlots`; `OnLockChanged` passes the record's `facts.locked` (false for an empty slot) and accepts a nil slot; `env` is read fresh on every call; `ns.UI.UpdateSortButton` is called after every state change and its absence is not an error; no pickup is issued when `PickupItem` is nil. Depends on T015
- [x] T016 [US1] Create `Sorter.lua` per contracts/sort.md § `ns.Sorter`: `Start` (the only way a run begins, FR-004; cancels an active run without a message), `Stop(reason)`, `IsActive`, `OnBagsSettled`, `OnLockChanged(bag, slot)` (both return at once, before building `slots` or `env`, when no run is active: they are called on every bag event during normal play, Principle IV); builds `env` fresh for every call and takes `slots` from `ns.Inventory:OrderedSlots()` (the scan the window shows, FR-014); performs a `move` action as `ns.Compat.PickupItem(from)` then `ns.Compat.PickupItem(to)` in the same call for each move in order; `done` and `CANCELLED` print nothing, any other stop reason prints `ns.L["SORT_STOP_" .. reason]` once through `ns.Core.Say`; calls `ns.UI.UpdateSortButton()` (nil-safe) after every state change. No `OnUpdate`, no hook, no secure frame, no other item call. Makes T037 pass. Depends on T009, T010, T015, T037
- [x] T017 [US1] In `Bagger.toc` add `Logic/Sort.lua` after `Logic/Layout.lua` and `Sorter.lua` after `Inventory.lua` (plan.md § Source Code). Depends on T016

**Checkpoint**: `busted` passes for the planner, the run and the driver. The sort cannot be
started in game yet: the button (T018) is added at the end of Phase 4, after the stop rules, so no
merged build can run a sort without them (Principle III).

---

## Phase 4: User Story 3 - A sort never leaves the bags in trouble (Priority: P1)

**Goal**: Every interruption stops the run cleanly with one message, nothing is left on the cursor,
item totals never change, and a stopped run never resumes (FR-004, FR-009, FR-011, FR-012, SC-002, SC-005).

**Independent Test**: Start a sort on a full inventory and enter combat during it; compare item
counts before and after (quickstart S8-S11, S13, S14, S16, S21).

### Tests for User Story 3 (write first, they must fail)

- [x] T019 [US3] In `tests/unit/sort_spec.lua` add `Sort.NewRun` cases for the stop rules, in the order of the common step in contracts/sort.md: the Start checks are repeated on every `OnSettled` / `OnLock` (combat found later gives COMBAT, a busy cursor CURSOR, a hidden window WINDOW); a flush while the batch's slots are still locked waits and is not `STUCK`; a sortable slot outside the batch that differs from the recorded content gives `CHANGED` (loot, an item used up); a settled, unlocked batch whose slots are unchanged gives `STUCK`; reaching `data-model.md` Sort run.limit (3 x the sortable slots at the start) gives `STUCK`; `OnLock` with `locked == true` on a slot outside the batch, or with a nil slot (equipped gear), gives `PLAYER`; a lock event for the batch's own slots does not stop the run; a `LOCKED` plan waits with an empty batch and is planned again at the unlock; `NOT_READY` stops; `OnRefused` for a `place` move or a merge inside one region gives `STUCK`; after any stop the run is IDLE and later `OnSettled` / `OnLock` calls return `wait` (never resumes, FR-004). Every stop reason is one of `data-model.md` § Sort run "Stop reasons". (The `NOT_READY` and `LOCKED`-at-`Start` cases may already pass after T015; the others must fail first.) Depends on T015 (same file as T013)

### Implementation for User Story 3 (and the button of User Story 1, last)

- [x] T020 [US3] In `Logic/Sort.lua` complete the run's common step and `run:OnRefused` (non-specialty case) per contracts/sort.md § `ns.Sort`, steps 1-6 in that order, using `data-model.md` Sort run.beforeID / beforeCount for the `CHANGED` and no-progress checks and Sort run.limit for the step limit. Makes T019 pass. Depends on T019
- [x] T021 [US3] In `Sorter.lua` add the refused-drop recovery and the watchdog (research R13, R2; `data-model.md` § Invariants): after each pickup pair check `ns.Compat.CursorBusy()`; if true call `ns.Compat.ClearCursor()` once, issue no further move of the batch and perform the action of `run:OnRefused(slots, env, move)`; this is the only `ClearCursor` call, never used on a cursor the player filled. After a `move`, and after a `wait` that follows `LOCKED`, arm one `C_Timer.After(3, ...)` carrying `run.token` (`data-model.md` Sort run.token): a stale token does nothing, a fresh one calls `Stop("TIMEOUT")`. First extend `tests/unit/sorter_spec.lua` (must fail first): a busy cursor after a pair leads to exactly one `ClearCursor`, no further pickup of that batch and the action of `OnRefused` (carry on for a move into a specialty bag, `STUCK` otherwise); `ClearCursor` is never called when the cursor is empty after the pair or was busy before `Start`; the watchdog is armed after a `move` and after a `LOCKED` wait, a callback with a stale token does nothing and one with the current token stops with `TIMEOUT`. Depends on T003 (G8 result), T016, T020
- [x] T022 [US3] Add the stop events: in `Sorter.lua` `ns.Sorter.RegisterEvents()` on the sorter's own frame, `PLAYER_REGEN_DISABLED` -> `Stop("COMBAT_STARTED")` and `MERCHANT_SHOW`, `MERCHANT_CLOSED`, `BANKFRAME_OPENED`, `BANKFRAME_CLOSED`, `MAIL_SHOW`, `MAIL_CLOSED`, `TRADE_SHOW`, `TRADE_CLOSED` -> `Stop("INTERACTION")`, each registered under `pcall` (names G4 reported as rejected are simply skipped); in `Core.lua` add the login step `Sorter.RegisterEvents` after `Inventory.RegisterEvents`; in `UI/Frame.lua` make `BaggerFrame` `OnHide` call `ns.Sorter.Stop("WINDOW")` (no-op when idle). First extend `tests/unit/sorter_spec.lua` (must fail first: each event maps to its reason and message, an event name the frame rejects is skipped without error, events do nothing when idle) and update the login-step list in `tests/unit/core_spec.lua` (it asserts the exact steps; its stub `ns` needs `ns.Sorter`). Depends on T017, T021
- [x] T018 [US1] In `UI/Frame.lua` add `ns.UI.BuildSortButton(parent, groupsButton)` (stored as `BaggerFrame.sortButton`, no new global) and `ns.UI.UpdateSortButton()` per contracts/sort.md § `ns.UI`: 20x20, `RIGHT` anchored to the groups button's `LEFT`; art from `SetNormalAtlas("bags-button-autosort-up")` when the button has that method and `ns.Compat.HasAtlas` says yes, else the one fallback constant set from the G3 result recorded by T003 (broom texture, else the text title button with `ns.L.SORT_BUTTON`); tooltip `ns.L.SORT`, or `ns.L.SORT_CANCEL` while a run is active; click calls `ns.Sorter.Start()`; busy look while active (highlight locked, icon desaturated when there is one), the button stays enabled. This task makes the sort reachable, so it comes after every stop rule exists. Depends on T003, T005, T017, T022

**Checkpoint**: US1 and US3 together are the first build with a sort button and the first fit for
play: quickstart S1-S4, S7-S11, S13, S14, S16, S17 and S21 are ready for the in-game run.

---

## Phase 5: User Story 2 - Combine partial stacks (Priority: P2)

**Goal**: Partial stacks of one item are merged before anything is placed (FR-008).

**Independent Test**: Split a stackable item into several partial stacks, sort: at most one partial
stack remains in the general-purpose bags and the total is unchanged (quickstart S5).

- [x] T023 [US2] In `tests/unit/sort_spec.lua` add `Sort.NextMoves` cases for merging inside a region (must fail first; `data-model.md` § Move, Move.kind `"merge"`): merges are planned before places; a merge needs two stacks of one item with `count < maxStack` in the same region; `from` is the smaller stack, `to` the larger, equal counts take the later one in bag order as `from`; full stacks and items with `maxStack` 1 are never merged; after repeated application at most one partial stack of an item remains per region and the item total is unchanged. Depends on T003 (G5 result), T020 (same file as T019)
- [x] T024 [US2] In `Logic/Sort.lua` add the merge step to `NextMoves` per `data-model.md` § Move (planning order: merges first; Move.kind `"merge"` inside one region). Makes T023 pass. Depends on T023

**Checkpoint**: Stacks merge; quickstart S5 (general-purpose part) ready.

---

## Phase 6: Specialty Bags (spec Clarifications, FR-005a, FR-005b, US2-2)

**Goal**: Matching items move from general-purpose bags into a specialty bag with room; a refused
move is skipped for the rest of the run; nothing leaves a specialty bag or enters a wrong one.

**Independent Test**: With a quiver, soul bag or profession bag that has room, sort: matching items
move in, the bag is sorted inside, nothing leaves it (quickstart S15, S15a; S5 specialty part).

- [x] T025 In `tests/unit/sort_spec.lua` add the specialty-bag cases (must fail first; `data-model.md` § Sortable slot and regions, § Move, Sort run.refused): `Sort.Accepts` is true only when both families are numbers sharing a bit (several bits, high bits; 0 and nil accept nothing; no bit library); `Sort.RefusedKey(itemID, bag)` is distinct per pair; planning order is merges, then stows, then places; Move.kind `"stow"` takes the first general-region slot whose item some specialty bag with an empty slot accepts, into the first empty slot of the first such bag in bag order; an item with nil `itemFamily` is never stowed; with every accepting bag full the item stays in the general region and is placed there; a general-region partial stack merges onto a partial stack of the same item in a specialty bag, never the reverse, and partial stacks in two different specialty bags are not merged with each other (US2-2); a pair in `refused` is neither stowed nor merged across regions and is placed in the general region; no move leaves a specialty bag or enters a bag that does not accept the item; `run:OnRefused` for a stow or a cross-region merge records the pair, drops the batch and plans on (steps 1, 5, 6); the refused set is empty in a new run and after `Stop`; a simulated run with a refusing bag ends with everything else sorted. Depends on T024 (same file as T023)
- [x] T026 In `Logic/Sort.lua` implement `Accepts`, `RefusedKey`, the stow step (`data-model.md` Move.kind `"stow"`), the merge across regions, the `refused` argument of `NextMoves` and the specialty branch of `run:OnRefused` with `data-model.md` Sort run.refused (emptied by `Stop` and at `done`), per contracts/sort.md § `ns.Sort` and `data-model.md` § Move. Makes T025 pass. Depends on T025

**Checkpoint**: quickstart S15 and S15a ready (S15 needs gate G7 to have passed; otherwise nothing is stowed).

---

## Phase 7: User Story 4 - A predictable order inside each group (Priority: P2)

**Goal**: Inside a group: quality, item type, item subtype, item ID, stack size, by numbers only;
the same items always end in the same arrangement; the window shows a group's general-purpose
slots before its specialty slots (FR-007, FR-007a..FR-007e, SC-007, SC-008).

**Independent Test**: Sort a known set of one category and compare slot by slot with the rules;
shuffle, sort again and compare (quickstart S6, S6a, S6b, S15b, S15c, S20).

### Tests for User Story 4 (write first, they must fail)

- [x] T027 [US4] In `tests/unit/sort_spec.lua` add the full-key cases for `Sort.Less` and the target order (`data-model.md` § Sort order, components 3-7): quality descending; class ID, subclass ID and item ID ascending; larger stack first; each rule decides only when all earlier ones tie; two different items tying on quality and kind are ordered by item ID; several copies of a pinned item: larger stack first, and pinned items ignore components 3-5 (FR-007c); facts that differ only in `link` or name text compare equal and no name is read (FR-007a); one fixed key, the same in the general region and in a specialty region (FR-005b, FR-007e); the same item set in 3 different starting arrangements ends in the same arrangement, identical stacks interchangeable (FR-007b, SC-008); after a simulated run every neighbouring pair inside each part of every group satisfies the rules (SC-007); when a full and a partial stack of one item must trade places, `from` is the larger stack (research R3; this only arises once stack size is part of the order). Depends on T026 (same file as T025)
- [x] T028 [P] [US4] Extend `tests/unit/layout_spec.lua` with `Layout.Group` cases (must fail first; `data-model.md` § Window sections): inside each category section the slots with `specialty ~= true` come first, then the slots with `specialty == true`, each part in input (bag) order, also when the specialty bag sits between two general-purpose bags; PINNED, EMPTY and KEYRING sections and the section order are unchanged; with no specialty bag, or with it last, the result equals the result before this feature (FR-007d). Depends on Phase 2

### Implementation for User Story 4

- [x] T029 [US4] In `Logic/Sort.lua` complete `Sort.Less` with components 3-7 of `data-model.md` § Sort order, by numbers only (no name, link text or localized string). Makes T027 pass. Depends on T027
- [x] T030 [US4] In `Logic/Layout.lua` change `Layout.Group` so each category section lists general-purpose slots before specialty slots, each part in bag order (contracts/sort.md § `ns.Layout`, research R14), and update the header comment that describes section order. Makes T028 pass; the existing 001 and 002 layout cases stay green. Depends on T028

**Checkpoint**: All stories pass their unit tests.

---

## Phase 8: Polish & Cross-Cutting Concerns

- [x] T031 [P] Update `README.md`: replace the wording that Bagger never sorts or moves items (lines 8-9 and any later mention) with: items are moved only while a sort the player started with the sort button is running, and never sold, deleted, used, equipped, mailed or traded; add the sort button to the feature description (what it does, the fixed order, second click cancels, not in combat). Depends on T022
- [x] T032 [P] Update the superseded 001 text (plan.md § Notes on earlier documents, research R9): in `specs/001-combined-bag-categories/spec.md` add a note under FR-006 that it is superseded for the sort button only, pointing to `specs/003-sort-bags-button/spec.md`; in `specs/001-combined-bag-categories/data-model.md` § CategorySection note the general-before-specialty order (research R14). The 001 `PickupContainerItem` grep lives only in 001 `tasks.md` T045 and 001 `research.md`, which are records of past runs and stay as they are; its replacement is `specs/003-sort-bags-button/quickstart.md` §1. Depends on T002
- [x] T033 [P] Add an `## [Unreleased]` entry to `CHANGELOG.md`: the sort button (merge, specialty bags, fixed order, cancel, stop rules), and under "Changed" the window's order inside a group when a specialty bag sits in a middle bag slot (no version bump in this feature). Depends on T030
- [x] T034 Final offline checks from `specs/003-sort-bags-button/quickstart.md` §1: `luacheck .` (0 warnings, 0 errors), `busted` (all green), and the item-action grep: `PickupContainerItem` and `ClearCursor` appear in `Compat.lua` only, `Compat.PickupItem` / `Compat.ClearCursor` are called from `Sorter.lua` only, the other names of the 001 check still give no match (FR-009), and no `OnUpdate` was added. Report if a tool is missing. Depends on T004-T033
- [x] T035 In-game verification (needs the user): run `specs/003-sort-bags-button/quickstart.md` §4 S1-S21 including the lettered rows (S6a, S6b, S10a, S10b, S15a, S15b, S15c) on the WoW Forever client (ruRU; S20 on enUS if possible), with the S12 timing procedure (3 runs, slowest counts, latency noted); record every result and any failure in `specs/003-sort-bags-button/research.md` under "Checklist results" and add the outcome to the `CHANGELOG.md` entry. A failed row is raised with the user as a new task; do not tick T035 until every row has passed or been decided. Depends on T034
- [x] T036 Only if S12 in T035 misses 15 seconds (otherwise record the measured times in `specs/003-sort-bags-button/research.md` and close this task as not needed): ask the user to run gate G9 of `specs/003-sort-bags-button/quickstart.md` §3; if it passes, confirm the Complexity Tracking row of `specs/003-sort-bags-button/plan.md` with the measured numbers and the user's go-ahead, raise `ns.Sort.BATCH` in `Logic/Sort.lua` to 4 (updating the `BATCH` case in `tests/unit/sort_spec.lua` first), re-measure S12, and raise to 8 at most if 4 still misses; if G9 fails or 8 still misses, change nothing further and take the numbers back to the user (FR-010, research R8). Depends on T035

---

## Phase 9: Fixes from in-game verification

- [x] T038 Fix for checklist row S4 (failed in T035, `research.md` § Checklist results): the reagent bag (bag IDs above `NUM_BAG_SLOTS`) reports bag family 0 on this client and was sorted as a general-purpose bag, so the game refused the moves. Tests first (must fail) in `tests/unit/compat_maxbag_spec.lua`, `tests/unit/compat_pickup_spec.lua`, `tests/unit/inventory_spec.lua` and `tests/unit/sort_spec.lua`, then: `Compat.IsReagentBag(bag)` and `facts.isReagent` (17th return of `GetItemInfo`, `true` only) in `Compat.lua`; `rec.reagentBag` and `specialty = true` for a reagent bag in `Inventory.lua`; in `Logic/Sort.lua` a reagent bag is a region of its own that accepts an item only when `facts.isReagent == true`. Update `contracts/sort.md`, `data-model.md`, `research.md` R10, `quickstart.md` (S4, S15) and `CHANGELOG.md`. In game: S4 and S15-S15c are re-run in T035. Depends on T034

---

## Dependencies & Execution Order

- **Gates**: T001 -> T002 -> everything else. T003 follows T002; its results are needed by T006
  (G5), T018 (G3), T021 (G8) and T022 (G4).
- **Foundational**: T004, T005, T008 in parallel after T002; T006 after T003; T007 after T004+T006;
  T009 after T008; T010 after T007.
- **US1**: T011 -> T012 -> T013 (same file); T014 after T012; T015 after T013+T014; T037 after
  T015; T016 after T009+T010+T015+T037; T017 after T016.
- **US3**: T019 after T015; T020 after T019; T021 after T016+T020; T022 after T017+T021; then T018
  (the button, US1) after T003+T005+T017+T022.
- **US2**: T023 after T020; T024 after T023.
- **Specialty bags**: T025 after T024; T026 after T025.
- **US4**: T027 after T026; T029 after T027; T028 any time after Phase 2; T030 after T028.
- **Polish**: T031 after T022; T032 any time after T002; T033 after T030; T034 after all code;
  T035 after T034; T036 after T035, conditional.
- **Fixes**: T038 after T034; T035 closes only after T038's rows are re-run.
- `tests/unit/sort_spec.lua` and `Logic/Sort.lua` are each edited by one task at a time: T011, T012,
  T013, T019, T023, T025, T027 and T014, T015, T020, T024, T026, T029 run strictly in that order.
  `tests/unit/sorter_spec.lua` and `Sorter.lua`: T037, T016, T021, T022 in that order.

### Parallel Opportunities

- After T002: T004, T005, T008, T028 and T032 (all different files), while T003 waits for the user; T006 as soon as T003 has the G5 result.
- T028/T030 (`Logic/Layout.lua`) can run beside any `Logic/Sort.lua` task.
- T031 and T033 together at the end.

## Requirement Coverage

| Spec | Tasks |
|------|-------|
| FR-001 | T018 |
| FR-002 | T003 (G3), T006, T007, T018 |
| FR-003 | T005, T018 |
| FR-004 | T013, T015, T037, T016, T019, T020 |
| FR-005 | T011, T012, T014 |
| FR-005a | T003 (G7), T021 (with its `sorter_spec` cases), T025, T026 |
| FR-005b | T012, T014, T027, T029 |
| FR-006 | T011, T014 |
| FR-007, FR-007a, FR-007b, FR-007c, FR-007e | T027, T029 (FR-007c pinned-list order also T011) |
| FR-007d | T028, T030; "no re-ordering between sorts" is checked by S6b in T035 |
| FR-008 | T003 (G5, G6), T023, T024, T025, T026 |
| FR-009 | T007, T037, T016, T034 |
| FR-010 | T012, T014, T019, T020, T036 |
| FR-011 | T013, T015, T019, T020, T021 (timeout), T022 |
| FR-012 | T005, T037, T016, T022 |
| FR-013 | T013, T015, T037, T016, T018 |
| FR-014 | T008, T009, T016; S17 in T035 |
| SC-001 | T013, T015, T016 |
| SC-002 | T012, T021, T025; S3, S9, S21 in T035 |
| SC-003 | T035 (S12), T036 |
| SC-004 | T012; S4 in T035 |
| SC-005 | T022, T034; S8, S9, S18 in T035 |
| SC-006 | T037, T016 (no `OnUpdate`, nothing done while idle), T035 (S12) |
| SC-007 | T027, T029, T030 |
| SC-008 | T027 |

## Implementation Strategy

- **Hard stop first**: T001 and T002. Nothing else starts until both pass.
- **MVP = Phases 2-4** (T004-T022 and T037): the button sorts by category and stops safely. The
  button itself (T018) is the last task of Phase 4, so the sort cannot be clicked before the stop
  rules exist.
- Then US2 (merging), specialty bags and US4 (order inside a group), each ending in a checkpoint.
- `ns.Sort.BATCH` stays 1 unless T036 applies.
- Per CLAUDE.md, one ticket and one branch per task (`003-TXXX-short-description`), a PR per task
  with auto-merge.
- **Base branch (user's decision, 2026-12-19)**: every task branch is created from, and every task
  PR targets, the feature branch `003-sort-bags-button`
  (`gh issue develop <issue> --name <branch> --base 003-sort-bags-button`), not `main`. `main`
  receives the sort only when the finished feature branch is merged. The feature documents are
  committed and pushed on that branch before T001, so gate results recorded in `research.md` land
  there.
