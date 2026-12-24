---

description: "Task list for 008-shift-right-click-empty-bag"
---

# Tasks: Empty a Bag with Shift+Right-Click

**Input**: Design documents from `/specs/008-shift-right-click-empty-bag/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R9, amendment R10-R14), data-model.md, contracts/empty-bag.md, quickstart.md (gates G1 and G2, checklist rows 1-43)

**Status**: T001 to T009 are merged (`2f2f287`) and stay as they are. The amendment of 2026-12-24 (plan.md §
Amendment) adds T011 to T017 in Phase 8. T010 keeps its ID but comes last, in Phase 9: the order of work is
T009, T011 to T017, T010.

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. Every code task changes its
specs in the same task, test first, so that `luacheck .` and `busted` are green at the end of each
task: every task is one branch and one PR (CLAUDE.md § Task tracking) and must be mergeable on its
own. A new `.lua` file is listed in `Bagger.toc` in the task that creates it. `UI/Frame.lua` had no
unit tests up to T009; T015 adds `tests/unit/steady_window_spec.lua` for its refresh. How the window looks
is still judged only by the in-game checklist.

**Existing specs, T001 to T009** (research R3, quickstart §1): in `tests/unit/sort_spec.lua`,
`tests/unit/sorter_spec.lua` and `tests/unit/hooks_spec.lua` cases were only added, no existing line was
changed or removed. The one stated exception was the hook count per bag button in
`tests/unit/bagbar_spec.lua` (T007).

**Existing specs, amendment** (research R10, quickstart §1): exactly seven existing cases change, all in
T011 and only in their expected destination: three in `tests/unit/empty_spec.lua`, four in the "emptying"
block of `tests/unit/sorter_spec.lua`. No case about the sort changes, and nothing in
`tests/unit/sort_spec.lua`. Everything else is only added. Baseline: 904 passing cases at `2f2f287`.

**Organization**: The order is that of plan.md § Notes for /speckit-tasks. US1 to US4 as first planned run on one
shared chain, so its parts are foundational (Phase 2) and the click that starts a run comes last among
the code tasks (T007, Phase 3): no merged state can start a run before the stop rules, the check for a
waiting spell and the window hold exist. Until T007 the game behaves exactly as before. The amendment is an
increment on that merged code, in a phase of its own (Phase 8). Paths are
relative to the repository root (the addon folder). No setup phase: the project, tooling and test
harness exist from feature 001.

**The gate blocks implementation** (plan.md § Summary, FR-022): T001 is run by the player in game, and
no other task may start before it is done. It is done: G1 and G2 passed, click b of G2, postponed at first,
on the same day (research.md § Gate results, § Checklist results). T010 still stays open until checklist rows
30 and 31 pass. The amendment needs no new gate (research R14).

**Terms**: "a sort" is a run without a job, "an emptying" a run with one (data-model.md § Job);
"the clicked bag" is defined in data-model.md § Clicked bag and destinations.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task). None here: the
  tasks run one after another.
- **[Story]**: US1 to US6 (spec.md); a task that serves two stories carries the first and names both

---

## Phase 1: Client Gates (in game, needs the player) - BLOCKS every other task

**Purpose**: Find out what the game does on Shift+right-click on a bag bar button and whether the
client can tell an addon that a spell or item effect is waiting for a target.

- [X] T001 Gates G1 and G2 (needs the player): ask the player to run G1 (three lines, clicks a to d) and then G2 (one line, clicks a and b, never with disenchanting) of `specs/008-shift-right-click-empty-bag/quickstart.md` §3, and to paste the printed lines and say what they saw (window opens or closes, a menu, something on the cursor, whether the cursor still waits after G2 click b). Record both in `specs/008-shift-right-click-empty-bag/research.md` § "Gate results" with the date: the printed lines, the matching row of each outcome table, and the variant that is therefore built: the handler's script (`PreClick`, or `OnMouseUp` acting only while the button is still under the mouse, research R1; for a double `PreClick` the hold on both and the start on the release only), how long the hold lasts (current tick, or the measured duration), which spell function exists, and whether a waiting spell is also remembered from `OnMouseDown`. If the table asks for a hold with a duration, also change `decider:Hold` in `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Hooks` decider and `ns.UI`, and `heldTick` in `specs/008-shift-right-click-empty-bag/data-model.md` § Window hold, to that duration, so that T006 builds from them. If a table row says "back to you", or the first G1 line prints `nil` for the Ctrl or Alt function, stop and bring it to the player; nothing is implemented before the decision is recorded. If the player has nothing that waits for a target, G2 click b is recorded as "postponed" and this task may be closed with the first G2 line and click a (plan.md § Summary); T010 then stays open until rows 30 and 31 pass. No Lua change. Implements FR-022, research R1, R2, R9. Done when: § "Gate results" names one variant for each point above and nothing is waiting for a decision of the player. Depends on: nothing

**Checkpoint**: the trigger, the hold and the waiting-spell check are confirmed or have a recorded variant. Code tasks may start.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The shared run with its stop rules, the planner, the driver with its messages, and the
helpers the click needs. Nothing calls them for an emptying yet.

- [X] T002 Let the sort's run carry a job, in `Logic/Sort.lua`, per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Sort`, `specs/008-shift-right-click-empty-bag/data-model.md` § Run and research R3, R5, R6, R9: `run:Start(slots, env, job)` keeps the job until the next start and still cancels while `WAITING`, whatever `job` is; with a job the planner is `job.NextMoves` and the limit uses `job.stepFactor` (data-model.md § Job: Job.stepFactor, Job.NextMoves, Job.Outcome, Job.RefusedKey); the check of `env.spellWaiting` runs after the start checks and again whenever the planner returns a move or a reason, not when nothing is left to move; a settled, unlocked move is judged by `job.Outcome`; `run:OnRefused` always remembers `job.RefusedKey(move)` and plans on; new `run:OnTimeout(slots, env)`. FR-010 also needs this, with a job only: when a run drops a refused move and the next plan is `LOCKED`, the wait must have a watchdog of its own, so the action is `{ type = "wait", locked = true }` with a new token (today `plan()` returns a plain wait there, because the batch is already empty, and the wait would have no time limit). Without a job no action, reason or order changes, and `Sort.NextMoves`, `Less` and `Accepts` are untouched. First add to `tests/unit/sort_spec.lua` (existing cases unedited; use a small stub job, `Logic/Empty.lua` does not exist yet) the `sort_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1, each `Outcome` value, the step limit with `job.stepFactor`, and the watchdog case above after `OnRefused`, after a `refused` outcome and after `OnTimeout`. Implements FR-004, FR-008, FR-010, FR-012, FR-013, FR-014, US2. Done when: the new cases pass, every existing case passes unedited, `luacheck .` is 0/0. Depends on: T001
- [X] T003 Create the pure `Logic/Empty.lua` (`ns.Empty`, no WoW API) per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Empty` and research R4, R5: `Count`, `NextMoves` (destination order, bag order and loaded details as in R4; destinations as in `specs/008-shift-right-click-empty-bag/data-model.md` § Clicked bag and destinations; returns moves as in data-model.md § EmptyMove: EmptyMove.kind, EmptyMove.fromBag, EmptyMove.fromSlot, EmptyMove.toBag, EmptyMove.toSlot, EmptyMove.itemID, EmptyMove.count, EmptyMove.toCount, EmptyMove.moved), `RefusedKey`, `Outcome` (every row of the table in R5) and `NewJob` (data-model.md § Job: Job.bag, Job.stepFactor, Job.NextMoves, Job.Outcome, Job.RefusedKey). Use `ns.Sort.Accepts` for families; nothing errors on empty or malformed input. In `Bagger.toc` add `Logic/Empty.lua` after `Logic/Sort.lua`. First create `tests/unit/empty_spec.lua` (loaded through `tests/helpers/load.lua`) with the `empty_spec.lua` and "Whole runs" cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1; the whole runs use the real run of `Logic/Sort.lua` and a fixed random seed, and include the worst case of R4. Implements FR-006, FR-007, FR-008, FR-009, FR-013 (contents changed), US1, US4; SC-002 and SC-003 offline. Done when: the cases pass, `luacheck .` is 0/0 and nothing in the addon calls the module yet. Depends on: T002
- [X] T004 Drive an emptying from `Sorter.lua` and add its texts, per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Sorter` and § Locale and research R6, R7, R9: `Sorter.Empty(bag)` with its checks in the contract's order (no bag, active run, empty bag, then start), `Sorter.IsEmptying()`, `env.spellWaiting` for an emptying only, the message prefix `EMPTY_STOP_` for an emptying, `EMPTY_LEFT` with the number of occupied slots on `done` when it is above 0, nothing for `CANCELLED`, and the watchdog performing the action of `run:OnTimeout(slots, env)`. The pickup pair, the cursor check and `ClearCursor` stay the only item calls. Update the header comment of `Sorter.lua`, which names the sort button as the only start. Add every key of the contract's Locale table with exactly those texts to `Locale/enUS.lua` and `Locale/ruRU.lua`. First add the `sorter_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 to `tests/unit/sorter_spec.lua` (existing cases unedited, the one that compares the sort's whole `env` included), plus one for a drop refused while the item's slot is still locked: the watchdog is armed and stops the run with `TIMEOUT` (T002); and create `tests/unit/locale_spec.lua`: every `EMPTY_` key exists in both languages, and there is one per stop reason of `specs/008-shift-right-click-empty-bag/data-model.md` § Run except `CANCELLED`. `ns.Compat.SpellWaiting` is stubbed here; T005 adds it, and nothing calls `Sorter.Empty` before T007. Implements FR-010, FR-011, FR-012, FR-013, FR-014, FR-016, FR-017, FR-018, FR-019, US2, US3. Done when: the new cases pass, the existing ones pass unedited, `luacheck .` is 0/0. Depends on: T003
- [X] T005 Add the client questions and the button rule: `OnlyShiftDown` and `SpellWaiting` in `Compat.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Compat` and research R1, R9, with the functions T001 confirmed; `ns.BagHover.CanEmpty(source)` in `Logic/BagHover.lua` per § `ns.BagHover`, `ns.BagBar` and `specs/008-shift-right-click-empty-bag/data-model.md` § Clicked bag and destinations. In `Compat.lua` also correct the comments at `PickupItem` and `ClearCursor` so that they name sorting and emptying (plan.md § Source Code). In `.luacheckrc` add to `read_globals`: `IsShiftKeyDown`, `IsControlKeyDown`, `IsAltKeyDown`, `IsMetaKeyDown`, `SpellIsTargeting`, `SpellCanTargetItem`. First create `tests/unit/compat_click_spec.lua` and extend `tests/unit/baghover_spec.lua` with their cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 (`CanEmpty`: true for bags 1 to 5, false for the backpack, the keyring and malformed sources). Implements FR-001, FR-003, FR-012 (waiting spell; "cannot tell" is nil). Done when: the cases pass, `luacheck .` is 0/0. Depends on: T004
- [X] T006 Hold the window and name the emptying on the sort button: `decider:Hold(now)` in `Logic/Hooks.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Hooks` decider and `ns.UI`, research R2 and `specs/008-shift-right-click-empty-bag/data-model.md` § Window hold (`heldTick`), or with the duration recorded by T001; `ns.UI.HoldWindow()` in `UI/Frame.lua`, while `onHook` still hides the default container frames; in `UI/Frame.lua` the sort button's tooltip is `ns.L.EMPTY_CANCEL` when `ns.Sorter.IsEmptying()`, else as before (the busy look needs no change), and the comments that speak only of a sort (tooltip, busy look, `onFrameHide`) say that an emptying counts too. First add the `hooks_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 to `tests/unit/hooks_spec.lua` (existing cases unedited), and that `Apply` works as usual again after the hold. Implements FR-005, FR-015. Done when: the cases pass, `luacheck .` is 0/0, and nothing calls `HoldWindow` yet. Depends on: T005

**Checkpoint**: everything an emptying needs exists and is unit-tested; the game behaves exactly as before.

---

## Phase 3: User Story 1 - Empty a bag with one click (Priority: P1) MVP

**Goal**: With the window open, Shift+right-click on an equipped bag's or the reagent bag's button
moves that bag's items into the other carried bags; every other click stays as it is.

**Independent Test**: With the window open and enough room elsewhere, Shift+right-click an equipped
bag's button: the bag ends up empty, every item is in another carried bag and item totals are
unchanged (quickstart §4 rows 2-7).

- [X] T007 [US1] Add the click to `UI/BagBar.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.BagHover`, `ns.BagBar` and research R1, R2: for each found button with `ns.BagHover.CanEmpty(source)`, `HookScript("PreClick", handler)` in its own `pcall`; the handler returns unless the mouse button is `"RightButton"`, `ns.Compat.OnlyShiftDown()` is true and the window is shown, then calls `ns.UI.HoldWindow()` and after it `ns.Sorter.Empty(source.bag)`. Build the variant recorded by T001 in `specs/008-shift-right-click-empty-bag/research.md` § "Gate results" if it differs (`OnMouseUp`, acting only while the button is still under the mouse; start on the release only, a waiting spell remembered from `OnMouseDown`). Never `RegisterForClicks`, `SetScript` or any other change to the button. Update the file's header comment. First add the `bagbar_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 to `tests/unit/bagbar_spec.lua`; the only existing line that changes is the hook count of a bag button (3 to 4, or the number the variant needs; the backpack stays at 3). The spec's `mockFrame.fire` passes only the frame, so the new cases pass the mouse button through a separate added helper, or call the recorded handlers directly; `fire` itself stays as it is. Implements FR-001, FR-002, FR-003, FR-004, FR-005, FR-020, US1. Done when: the cases pass, `luacheck .` is 0/0, `grep -rn "RegisterForClicks" UI/BagBar.lua` finds nothing. Depends on: T001, T006

**Checkpoint**: the feature works in game for US1 to US4 as first planned; quickstart §4 can be tried.

---

## Phase 4: User Story 2 - Emptying never leaves the bags in trouble (Priority: P1)

**Goal**: An emptying does not start when it is unsafe, stops cleanly with a reason when something
gets in the way, and never resumes by itself.

**Independent Test**: Start emptying a full bag and enter combat while it runs: item totals are
unchanged, nothing is on the cursor and a message gives the reason (quickstart §4 rows 7-18, 24, 30,
31).

No task of its own: the stop rules must exist before the click does. They are T002 (run), T003
(`Outcome`), T004 (messages, driver) and T005 (`SpellWaiting`).

---

## Phase 5: User Story 3 - Move what fits and say what is left (Priority: P2)

**Goal**: Without room for everything, Bagger moves what fits and says how many slots stay occupied.

**Independent Test**: Leave fewer free slots elsewhere than the bag has items, without partial stacks
to top up, and click: the free slots fill up and the number in the message equals the slots still
occupied (quickstart §4 rows 19, 20).

No task of its own: the planner is T003, `EMPTY_LEFT` is T004.

---

## Phase 6: User Story 4 - Items go where they belong (Priority: P2)

**Goal**: Items top up stacks first, then go into a matching specialty bag, then into general space, the
backpack last (amendment).

**Independent Test**: Put a partial stack, a reagent and an ordinary item in the bag, with a matching
partial stack and a free reagent bag slot elsewhere: the stack is topped up, the reagent is in the
reagent bag, the ordinary item in an ordinary bag or the backpack (quickstart §4 rows 22, 23, 32).

No task in this phase: the destination order is part of the planner, T003. That the backpack's free slots
come last (US4-6, US4-7) is T011 in Phase 8.

---

## Phase 7: Polish & Cross-Cutting Concerns

- [X] T008 Update `README.md` and `CHANGELOG.md` per `specs/008-shift-right-click-empty-bag/plan.md` § Documentation changes: in `README.md` the introduction (items move only during a sort or an emptying that the player started, and only inside the carried bags; "Apart from a sort" to match), a new section "Emptying a bag" after "Sorting" with the points the plan lists, the added sentence in "Sorting", and the project layout line; in `CHANGELOG.md` an entry under `[Unreleased]` / Added. Name the buttons in general words, not by their global names. No `## Version:` change and no edit to older specs. Implements FR-023. Done when: no sentence in `README.md` still says that only the sort button moves items, and the described gesture matches what T007 built. Depends on: T007
- [X] T009 Final offline check of `specs/008-shift-right-click-empty-bag/quickstart.md` §1, recorded with the date in `specs/008-shift-right-click-empty-bag/research.md` under a new section "Offline check results": `luacheck .` reports 0 warnings and 0 errors; `busted` passes. Compare with the fixed start commit `84e211c`, not with `main`: `git diff 84e211c HEAD -- tests/unit/sort_spec.lua tests/unit/sorter_spec.lua tests/unit/hooks_spec.lua` only adds lines; in `tests/unit/bagbar_spec.lua` the only existing line that differs is the hook count of a bag button, everything else is added (`mockFrame.fire` unchanged); the other specs that existed are unchanged except for additions in `tests/unit/baghover_spec.lua`; the files the contract § Project files lists as unchanged are unchanged; `Bagger.toc` gains only `Logic/Empty.lua`. The pickup function `PickupContainerItem` is named in `Compat.lua` only, and `Compat.PickupItem` and `Compat.ClearCursor` are called from `Sorter.lua` only; `UI/BagBar.lua` has no `RegisterForClicks`; `Logic/Empty.lua` uses no WoW API; there is no new global, event, `OnUpdate`, frame, setting or saved value. Fix what fails in the file concerned. Done when: every point is recorded as passed. Depends on: T008

---

## Phase 8: Amendment - backpack last, steady window, emptied bag last (US4, US5 and US6, P2 and P3)

**Goal**: Free slots of the backpack are used last (US4-6, US4-7). During an emptying no slot changes its
place, and the window is laid out once at the end (US5). An ordinary bag that was emptied completely shows its
slots last among the empty ones (US6). In combat the window follows every bag change in place (FR-027).

**Independent Test**: US4: with free slots in the backpack and another ordinary bag, the other bag fills up
first (quickstart §4 row 32). US5: empty a bag with items of several categories, with "separate groups" off
and on; no slot moves until the end, then the window is laid out once (rows 26, 33-35). US6: empty the first
bag with free slots left in a later one; the later bag's empty slots come first, and after closing and
reopening the window the order is the usual one (rows 36-42). FR-027: loot in combat shows at once (row 43).

**Order**: `UI/Frame.lua` (T015) comes last among the code tasks. It is what holds the layout back, so the
layout at the end of a run (T013) and the call that clears a waiting one (T014) must be merged before it:
no merged state can leave the window in an old order. T011 changes only where items go; T012 to T014 change
nothing the player sees.

- [X] T011 [US4] Let the planner use the backpack's free slots last, in `Logic/Empty.lua`, per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Empty` (`NextMoves`), research R10 and `specs/008-shift-right-click-empty-bag/data-model.md` § Clicked bag and destinations (destination slots): in `destinationOf` the first open free slot of the backpack (bag 0) is remembered apart from the first one of the other ordinary bags and used only when there is no other. Topping up (step 1) and specialty bags (step 2) stay in bag order, the order of the slot list and `STEP_FACTOR` do not change; correct the comment above the function. First change the expected destination, and nothing else, in the seven existing cases of R10. In `tests/unit/empty_spec.lua`: "takes the first destination in bag order within each step" (only its third assertion: `1:1>2:1 free`), "keeps a bag's free slots open after a refused top-up" (its second: `1:1>2:1 free`), "asks for the item family only when another carried bag needs it" (both destinations: `1:1>2:1 free`). In `tests/unit/sorter_spec.lua`, block "emptying": "moves the bag's items out one move at a time and ends silently" (pickups `1:1`, `2:1`, then `1:2`, `2:2`; arrangement `0, 0, 0, 10, 20`), "refused at once is put back and the run goes on elsewhere" and "refused without a word is dropped by the watchdog and the run goes on" (pickups `1:1`, `2:1`, `1:1`, `0:1`), "with the item's slot still locked waits under a watchdog of its own" (pickups `1:1`, `2:1`). Inputs, case names, messages, timers and all other assertions stay. If any other case fails, the code is wrong, not the case. Then add to `tests/unit/empty_spec.lua` the destination cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 "Added by the amendment": another ordinary bag's free slot before the backpack's, also when that bag comes later; the backpack when it is the only one left, and until it is full; a refused free slot in every other ordinary bag leads to the backpack; stacks in the backpack are still topped up in bag order; a specialty bag still comes before both. Implements FR-007 step 3, SC-001, SC-009, US4-6, US4-7. Done when: the new cases pass, the only changed existing lines of `tests/unit/` are the expectations named above, `tests/unit/sort_spec.lua` is untouched, `busted` passes with at least the 904 cases of the baseline, `luacheck .` is 0/0. Depends on: T009
- [X] T012 [US6] Add the two pure parts of "emptied bag last", which nothing uses yet. `ns.Empty.EmptySize(slots, bag)` in `Logic/Empty.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Empty`: the number of slots of an ordinary bag without any item, else nil. `ns.Layout.Group(slots, lastBag)` in `Logic/Layout.lua` per § `ns.Layout` and research R13: the ordinary empty slots of `lastBag` go to the end of the `EMPTY` section in input order; keyring and specialty slots are decided before that and never look at `lastBag`. Name `lastBag` in the function's comment. First add the cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 "Added by the amendment": in `tests/unit/empty_spec.lua` for `EmptySize` (an empty ordinary bag, the backpack included; one item; specialty bag; reagent bag; keyring; no such bag; malformed input), and in `tests/unit/layout_spec.lua` for `Group` with `lastBag` (its empty slots last and in slot order; the same set of slots; items, pinned item, specialty blocks and keyring unchanged; `lastBag` nil, unknown, without empty slots or a specialty bag gives the result of today; `lastBag` with the only empty slots leaves them where they always are; the input list is not changed). No existing case is edited. Implements FR-026 (order), SC-010, US6. Done when: the cases pass, every existing case passes unedited, `luacheck .` is 0/0, and no file calls `EmptySize` or passes a second argument to `Group`. Depends on: T011
- [ ] T013 [US5] Handle the begin and end of an emptying in `Sorter.lua` (US5, US6), per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Sorter`, research R12, R13 and `specs/008-shift-right-click-empty-bag/data-model.md` § Held layout and emptied bag, which defines the three module-local values `begun`, `lastBag` and `lastSize`. In `Sorter.Empty`, right after `run:Start` returns and before its action is handled: if `run:IsActive()`, set `begun` and clear the last bag. In `handle`, a `done` or `stop` action of a run that has begun calls a new local `finish(reason)` once, after the message: it clears `begun`, sets the last bag and its size from `ns.Empty.EmptySize` of the job's bag unless the reason is `WINDOW` (else none), then calls `ns.UI:Refresh()` once, nil-safe for a missing `ns.UI` or `Refresh`. New `Sorter.LastBag()`: without an order it returns nil and reads nothing; when `EmptySize` differs from the stored size the order is over for good. `Sorter.OnBagsSettled` calls it first, before its early return, so an idle flush without an order still builds nothing (Principle IV). New `Sorter.WindowClosed()`: `Stop("WINDOW")`, then, if there is a last bag, clear it and refresh once. A sort does none of this. Correct the comments that this makes untrue: the file header also names the begin and end of an emptying (one layout at the end) and `LastBag`, and the comment at `Sorter.OnBagsSettled` says that it asks `LastBag` first and only then returns when no run is active, with nothing built unless an order applies. First add to `tests/unit/sorter_spec.lua`, with a counting `ns.UI.Refresh`, the `sorter_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 "Added by the amendment": exactly one call, with the run already idle, for each way a run ends (finished, items left, each stop reason, cancelled by the sort button and by a bag button, watchdog, refused drop that ends the run), and also when the run ends inside the first `handle`; no call for a refused start, an empty bag, a slot without a bag, a run that finds no place, or a sort. `LastBag` set after a finished run and after a stop that finds the bag empty; not set with items left, for a specialty bag, for `WINDOW`, or when the last move is still settling at the end, also if the bag turns out empty afterwards; ended by an item (also one that leaves again), another size, a missing bag, a bag that is now a specialty bag, the next run and `WindowClosed`; kept by a refused start, a click on the empty bag, loot elsewhere and a sort that leaves the bag alone. `WindowClosed` during an emptying, after it while an order applies, and with neither: one, one and no call; "WindowClosed during a sort while an order applies: the sort's message and exactly one Refresh"; during a sort without an order: the message and no call. No existing case is edited. Until T015 the window still lays out at every flush and once more at the end, and it does not ask for `LastBag`: nothing gets stuck and the order of the slots is as before. Implements FR-025, FR-026 (begin and end), SC-008, SC-010, US5-2, US6-2, US6-3, US6-4. Done when: the cases pass, every existing case passes unedited, `luacheck .` is 0/0. Depends on: T012
- [ ] T014 [US5] Prepare `Inventory.lua` for the steady window, per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Inventory` and research R11, R12: in combat `Inventory.Flush` calls `ns.UI:RefreshContents()` after `requestRefresh` has held the layout request back, nil-safe while `ns.UI` or that function is missing (T015 adds it), with or without an emptying; out of combat nothing changes, and `Sorter.OnBagsSettled` is still called last. The call is in `Flush`, not in `requestRefresh`, whose other callers redraw their slots already. New `Inventory.OnLaidOut()` clears `layoutPending` and `pendingDirty`. Extend the section comment that lists the UI calls of this file. First add to `tests/unit/inventory_spec.lua` the cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 "Added by the amendment": a flush in combat calls `RefreshContents` once, before `OnBagsSettled`, and still no `Refresh`; `PLAYER_REGEN_ENABLED` then asks for one; out of combat `RefreshContents` is not called; no error without the function; after `OnLaidOut` the waiting layout is gone, and a later change in combat is held again. No existing case is edited. Implements FR-027 and FR-025 (inventory part), SC-011. Done when: the cases pass, every existing case passes unedited, `luacheck .` is 0/0; the game still behaves as after T013. Depends on: T013
- [ ] T015 [US5] Keep the window steady in `UI/Frame.lua` (US5, US6, FR-027), per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Hooks` decider and `ns.UI`, Amendment, and research R11 to R13. New `UI:RefreshContents()`, which goes by the slots the last layout placed (`placed`), not by the records: for every placed (bag, slot) take the bound button with `ItemButtons.Acquire(bag, slot)`; if `ns.Inventory.slots[bag][slot]` exists, set `rec.button` to it and call `ItemButtons.Update(button, rec)`; if not, call `Update` with one reused record that holds only `bag` and `slot`, so that the slot looks empty (not `ItemButtons.Clear`, which leaves a running cooldown). Then the free-slot count. It lays out nothing and skips slots that were not placed; `UI/ItemButtons.lua` does not change. `UI:Refresh`: in combat or while `ns.Sorter.IsEmptying()` set `UI.layoutPending`, call `RefreshContents` and return; otherwise lay out, clear `UI.layoutPending` and call `ns.Inventory.OnLaidOut()`. `layoutAll` uses `ns.Layout.Group(slots, ns.Sorter.LastBag())`. `onFrameHide` calls `ns.Sorter.WindowClosed()` instead of `ns.Sorter.Stop("WINDOW")`. Keep the file's guard for a missing `ns.Sorter`. `SetSeparateGroups` stays as it is; correct the comments that say a layout waits only for combat. No flag of the window's own for "emptying": it asks the run (plan.md § Risks). First create `tests/unit/steady_window_spec.lua` with the real `Inventory.lua`, `Sorter.lua`, `UI/Frame.lua` and the `Logic/` files they need, on a stub client whose globals are set through `_G` and restored afterwards (`.luacheckrc` stays). Case (k) uses the real `UI/ItemButtons.lua`, as quickstart §1 asks; the others may use a stub of it that keeps one button per bag and slot. Count layouts and record each button's contents and place. Cases, those of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 for this spec plus the edge cases of spec.md: (a) during a run no layout, while the vacated slot shows empty, the new slot its item, and the free-slot count follows, each on the button already bound to that bag and slot, in both display modes; (b) the same for a lock event, late item data and the "separate groups" button, whose mode shows at the end; (c) one layout at the end, for finished, cancelled and stopped runs, the emptied bag's slots last in both display modes; none after a click that starts nothing; (d) usual order again after closing and reopening, an item in the bag, and a bag taken off or of another size; (e) keyring slots added during a run are skipped without an error and the run goes on; a bag put on or taken off stops it; the new slots appear, and the old ones go, in the layout at the end; (f) a run that ends under lockdown and settles later: no layout in combat, contents and count right, one layout after it, with the two `PLAYER_REGEN_ENABLED` handlers in either order; (g) closing the window during a run, after it, and in combat, also reopened before combat ends; (h) an item that enters and leaves the emptied bag in combat ends its order; (i) a sort still lays out at every flush; (j) "a flush in combat without an emptying updates every slot and the free-slot count in place": no layout until combat ends, then one; (k) in combat, without an emptying, a bag with items (one stacked, one with a running cooldown) is taken off, and then none, a smaller, an equal or a larger one is put on: after each flush the placed slots show the actual contents, or look empty (no icon, count or cooldown) when they are gone, a later lock event reaches the slots of the new bag, no button is created or moved, and after combat there is exactly one layout, with the new slots. Implements FR-021, FR-024, FR-025, FR-026, FR-027, SC-008, SC-010, SC-011, US5, US6. Done when: the cases pass, every existing case passes unedited, `luacheck .` is 0/0, and `UI/ItemButtons.lua`, `Bagger.toc` and `.luacheckrc` are unchanged. Depends on: T012, T013, T014
- [ ] T016 Update `README.md` and `CHANGELOG.md` for the amendment, per `specs/008-shift-right-click-empty-bag/plan.md` § Documentation changes, "Amendment". `README.md`, "Emptying a bag": where items go, with the backpack's free slots last and why; slots stay where they are during an emptying and the window is rearranged once at the end; the slots of an ordinary bag that was emptied completely come last among the empty slots, and what ends that; "separate groups" clicked during an emptying shows when it ends. `README.md`, "The window": the sentence that the empty slots come last points to that exception. `CHANGELOG.md`, `[Unreleased]`: under Added correct the emptying entry in place (backpack last, steady window, emptied bag's slots last); under Fixed, a new heading, say that when the bags change in combat the slots shown and the free-slot count follow at once instead of after combat. No `## Version:` change, no edit to released entries or older specs. Implements FR-023. Done when: every point of the plan's list is in the two files, nothing in them contradicts T011 to T015, and `luacheck .` and `busted` still pass. Depends on: T015
- [ ] T017 Final offline check of the amendment (`specs/008-shift-right-click-empty-bag/quickstart.md` §1), recorded with the date and the checked commit in `specs/008-shift-right-click-empty-bag/research.md` § "Offline check results" under a heading of its own, "Amendment (T011 to T016)"; the results of T009 stay. `luacheck .` reports 0 warnings and 0 errors; `busted` passes, with the number of cases against the baseline of 904. Compare with the merged code before the amendment, `2f2f287`, not with `main`: `git diff 2f2f287 HEAD -- tests/unit/` changes existing lines only in the seven cases T011 names, and there only the expected destination; `sort_spec.lua`, `hooks_spec.lua`, `bagbar_spec.lua`, `baghover_spec.lua`, `compat_click_spec.lua`, `locale_spec.lua`, `itembuttons_spec.lua` and every other existing spec not named here are unchanged; `layout_spec.lua` and `inventory_spec.lua` only gain lines; the one new spec is `steady_window_spec.lua`. Of the addon's Lua files only `Logic/Empty.lua`, `Logic/Layout.lua`, `Sorter.lua`, `Inventory.lua` and `UI/Frame.lua` differ; `UI/ItemButtons.lua`, `Bagger.toc`, `.luacheckrc` and all others that `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § Project files lists for the amendment are unchanged. `PickupContainerItem` is named in `Compat.lua` only, and `Compat.PickupItem` and `Compat.ClearCursor` are called from `Sorter.lua` only; `UI/BagBar.lua` has no `RegisterForClicks`; `Logic/Empty.lua` and `Logic/Layout.lua` use no WoW API; no new client function, global, event, `OnUpdate`, frame, setting, text or saved value (research R14). Every item of quickstart §1 "Added by the amendment" has a case. Fix what fails in the file concerned. Done when: every point is recorded as passed. Depends on: T016

**Checkpoint**: the amendment is complete and checked offline; only the player's checklist is left.

---

## Phase 9: Acceptance (in game, needs the player)

- [ ] T010 In-game checklist (needs the player): ask the player to install the build with T011 to T017 and run rows 1-43 of `specs/008-shift-right-click-empty-bag/quickstart.md` §4 on it (Bagger only, script errors on; ruRU, and enUS for row 29 if available), and record each row as PASS, FAIL or N/A with notes, the date and the build in `specs/008-shift-right-click-empty-bag/research.md` § "Checklist results", with the three times and the latency of row 21. Results from the build at `2f2f287` do not count for the rows, row 2 included (quickstart §4, "After the amendment"); only gate G2 click b keeps its result: it passed on 2026-12-24. The entry "Reported by the player, open" (the window reshuffles after every move) is closed there with the result of row 33. A row that cannot be run is N/A with the reason, except rows 30 and 31: they must pass (plan.md § Summary). If one of them shows that a waiting effect is not reported, the outcome table of gate G2 (quickstart §3) applies, and "back to you" is the player's decision. A failed row gets its own fix task before this one is closed. Verifies FR-001 to FR-027 as far as the client can show them, and SC-001 to SC-011. Done when: every row has a result from the new build, none is FAIL, and rows 30 and 31 are PASS. Depends on: T001, T009, T011, T012, T013, T014, T015, T016, T017

---

## Dependencies & Execution Order

### Phase Dependencies

T001 -> T002 -> T003 -> T004 -> T005 -> T006 -> T007 -> T008 -> T009 (all merged) -> T011 -> T012 -> T013
-> T014 -> T015 -> T016 -> T017 -> T010. Each task starts when the one before it is merged. T007 and T010
also use the results of T001 directly, and T015 uses the new functions of T012, T013 and T014.

### User Story Dependencies

| Story | Tasks that build it | In-game rows |
|---|---|---|
| US1 (P1) | T002, T003, T004, T005, T006, T007 | 2-7 |
| US2 (P1) | T002, T003, T004, T005 | 7-18, 24, 30, 31 |
| US3 (P2) | T003, T004 | 19, 20 |
| US4 (P2) | T003, T011 | 3, 22, 23, 32 |
| US5 (P2) | T013, T014, T015 | 26, 33-35, 43 |
| US6 (P3) | T012, T013, T015 | 36-42 |

US2 to US6 can be tested on their own in game, but only after T007, because the click starts every run.
US4-6 and US4-7 need T011, US5 and US6 need T015.

### Coverage of the amendment

| Spec | Tasks | Unit cases | In-game rows |
|---|---|---|---|
| FR-007 step 3, SC-001 (free slot for the bag), SC-009, US4-6, US4-7 | T011 | `empty_spec` | 2, 32 |
| FR-021 (amended), FR-024, US5-1, US5-4 | T015 | `steady_window_spec` a, b | 26, 33, 34 |
| FR-024 ("separate groups"), US5-5 | T015 | `steady_window_spec` b | 26 |
| FR-025, SC-008, US5-2, US5-3 | T013, T014, T015 | `sorter_spec`, `inventory_spec`, `steady_window_spec` c, f, g | 33, 35, 42 |
| FR-026, SC-010, US6-1 to US6-4 | T012, T013, T015 | `empty_spec`, `layout_spec`, `sorter_spec`, `steady_window_spec` c, d, g, h | 36-42 |
| FR-027, SC-011, US5-6 | T014, T015 | `inventory_spec`, `steady_window_spec` f, j, k | 35, 43 |
| FR-023 (again) | T016 | - | - |
| FR-020, SC-006 (no "action blocked", no error) | T015, T017 | - | 1, 9, 35, 39, 43 |

| Edge case (spec.md § Edge Cases) | Tasks | In-game rows |
|---|---|---|
| Everything fits, but no free slot is left elsewhere | T011 | 32 |
| New slot away from its group, empty slot inside one, Hearthstone, order inside a specialty block | T015 (a, c) | 25, 33 |
| The game's own bag calls during the emptying click | T006, T007 (merged) | 2, 36 |
| A bag put on, taken off or swapped during a run; the keyring grows | T015 (e) | 18 |
| Loot right after a run, in the emptied bag or elsewhere | T013, T015 (d) | 37, 38 |
| The emptied bag on the cursor, and put back | none: no code looks at the cursor (research R13) | 38 |
| A sort while the order applies, also when the window closes during it | T013, T015 (i) | 42 |
| The window closes during a run, also in combat | T013, T015 (g) | 39, 42 |
| The emptied bag has the only empty slots | T012 | unit only |
| Click on an already empty bag, or an emptying that cannot start | T013 | 40 |
| Stopped while the last move settles, bag empty only afterwards | T013 | unit only |
| Whole interface hidden (Alt+Z) | T013, T015 (g): the same `OnHide` | 42 |
| A bag is taken off, swapped or put back in combat, if the game allows it | T015 (k) | 43 |

### Parallel Opportunities

None are planned: the tasks run one after another in one worktree. T005 and T006 did not use each
other's code and touched different files. In the amendment T014 uses nothing of T011 to T013, but each task
is merged before the next starts, so it stays in the chain.

---

## Parallel Example

Not applicable (see above).

---

## Implementation Strategy

### MVP First (User Story 1)

1. T001: the player runs the gates; code waits for the result.
2. T002 to T006: the run, planner, driver, texts and helpers, unit-tested, with no visible change.
3. T007: the click. This is the MVP; it already contains US2 to US4, because an emptying without the
   stop rules must never be merged.
4. **Stop and validate**: quickstart §4 rows 2-13. The player tried the merged build on 2026-12-24; the
   amendment comes from that.

### Incremental Delivery

T008 brought the documentation and T009 the offline check of the first plan. The amendment follows on top:
T011 (backpack last) is visible in game on its own, T012 to T014 prepare, T015 makes the window steady and
shows the emptied bag last, T016 updates the documentation, T017 is the final offline check. T010, the
player's checklist on the new build, comes last. The feature is finished when T010 is closed.

---

## Notes

- Each task leaves `luacheck .` at 0/0 and `busted` green; the specs of a change are in the same task.
- No release in this feature: the changelog entry goes under `[Unreleased]` and `## Version:` in
  `Bagger.toc` is not bumped.
- Tick tasks in this file and move their tickets on the Bagger board as they land (CLAUDE.md).
