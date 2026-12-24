---

description: "Task list for 008-shift-right-click-empty-bag"
---

# Tasks: Empty a Bag with Shift+Right-Click

**Input**: Design documents from `/specs/008-shift-right-click-empty-bag/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R9), data-model.md, contracts/empty-bag.md, quickstart.md (gates G1 and G2, checklist rows 1-31)

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. Every code task changes its
specs in the same task, test first, so that `luacheck .` and `busted` are green at the end of each
task: every task is one branch and one PR (CLAUDE.md § Task tracking) and must be mergeable on its
own. A new `.lua` file is listed in `Bagger.toc` in the task that creates it. `UI/Frame.lua` has no
unit tests; it is covered by the in-game checklist.

**Existing specs stay as they are** (research R3, quickstart §1): in `tests/unit/sort_spec.lua`,
`tests/unit/sorter_spec.lua` and `tests/unit/hooks_spec.lua` cases are only added, no existing line is
changed or removed. The one stated exception is the hook count per bag button in
`tests/unit/bagbar_spec.lua` (T007).

**Organization**: The order is that of plan.md § Notes for /speckit-tasks. All four stories run on one
shared chain, so its parts are foundational (Phase 2) and the click that starts a run comes last among
the code tasks (T007, Phase 3): no merged state can start a run before the stop rules, the check for a
waiting spell and the window hold exist. Until T007 the game behaves exactly as before. Paths are
relative to the repository root (the addon folder). No setup phase: the project, tooling and test
harness exist from feature 001.

**The gate blocks implementation** (plan.md § Summary, FR-022): T001 is run by the player in game, and
no other task may start before it is done. Only click b of gate G2 may be postponed, when the player
has nothing that waits for a target; T010 then stays open until checklist rows 30 and 31 pass. An
outcome marked "back to you" in quickstart §3 stops the feature until the player has decided.

**Terms**: "a sort" is a run without a job, "an emptying" a run with one (data-model.md § Job);
"the clicked bag" is defined in data-model.md § Clicked bag and destinations.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task). None here: the
  tasks run one after another.
- **[Story]**: US1 to US4 (spec.md)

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
- [ ] T003 Create the pure `Logic/Empty.lua` (`ns.Empty`, no WoW API) per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Empty` and research R4, R5: `Count`, `NextMoves` (destination order, bag order and loaded details as in R4; destinations as in `specs/008-shift-right-click-empty-bag/data-model.md` § Clicked bag and destinations; returns moves as in data-model.md § EmptyMove: EmptyMove.kind, EmptyMove.fromBag, EmptyMove.fromSlot, EmptyMove.toBag, EmptyMove.toSlot, EmptyMove.itemID, EmptyMove.count, EmptyMove.toCount, EmptyMove.moved), `RefusedKey`, `Outcome` (every row of the table in R5) and `NewJob` (data-model.md § Job: Job.bag, Job.stepFactor, Job.NextMoves, Job.Outcome, Job.RefusedKey). Use `ns.Sort.Accepts` for families; nothing errors on empty or malformed input. In `Bagger.toc` add `Logic/Empty.lua` after `Logic/Sort.lua`. First create `tests/unit/empty_spec.lua` (loaded through `tests/helpers/load.lua`) with the `empty_spec.lua` and "Whole runs" cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1; the whole runs use the real run of `Logic/Sort.lua` and a fixed random seed, and include the worst case of R4. Implements FR-006, FR-007, FR-008, FR-009, FR-013 (contents changed), US1, US4; SC-002 and SC-003 offline. Done when: the cases pass, `luacheck .` is 0/0 and nothing in the addon calls the module yet. Depends on: T002
- [ ] T004 Drive an emptying from `Sorter.lua` and add its texts, per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Sorter` and § Locale and research R6, R7, R9: `Sorter.Empty(bag)` with its checks in the contract's order (no bag, active run, empty bag, then start), `Sorter.IsEmptying()`, `env.spellWaiting` for an emptying only, the message prefix `EMPTY_STOP_` for an emptying, `EMPTY_LEFT` with the number of occupied slots on `done` when it is above 0, nothing for `CANCELLED`, and the watchdog performing the action of `run:OnTimeout(slots, env)`. The pickup pair, the cursor check and `ClearCursor` stay the only item calls. Update the header comment of `Sorter.lua`, which names the sort button as the only start. Add every key of the contract's Locale table with exactly those texts to `Locale/enUS.lua` and `Locale/ruRU.lua`. First add the `sorter_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 to `tests/unit/sorter_spec.lua` (existing cases unedited, the one that compares the sort's whole `env` included), plus one for a drop refused while the item's slot is still locked: the watchdog is armed and stops the run with `TIMEOUT` (T002); and create `tests/unit/locale_spec.lua`: every `EMPTY_` key exists in both languages, and there is one per stop reason of `specs/008-shift-right-click-empty-bag/data-model.md` § Run except `CANCELLED`. `ns.Compat.SpellWaiting` is stubbed here; T005 adds it, and nothing calls `Sorter.Empty` before T007. Implements FR-010, FR-011, FR-012, FR-013, FR-014, FR-016, FR-017, FR-018, FR-019, US2, US3. Done when: the new cases pass, the existing ones pass unedited, `luacheck .` is 0/0. Depends on: T003
- [ ] T005 Add the client questions and the button rule: `OnlyShiftDown` and `SpellWaiting` in `Compat.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Compat` and research R1, R9, with the functions T001 confirmed; `ns.BagHover.CanEmpty(source)` in `Logic/BagHover.lua` per § `ns.BagHover`, `ns.BagBar` and `specs/008-shift-right-click-empty-bag/data-model.md` § Clicked bag and destinations. In `Compat.lua` also correct the comments at `PickupItem` and `ClearCursor` so that they name sorting and emptying (plan.md § Source Code). In `.luacheckrc` add to `read_globals`: `IsShiftKeyDown`, `IsControlKeyDown`, `IsAltKeyDown`, `IsMetaKeyDown`, `SpellIsTargeting`, `SpellCanTargetItem`. First create `tests/unit/compat_click_spec.lua` and extend `tests/unit/baghover_spec.lua` with their cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 (`CanEmpty`: true for bags 1 to 5, false for the backpack, the keyring and malformed sources). Implements FR-001, FR-003, FR-012 (waiting spell; "cannot tell" is nil). Done when: the cases pass, `luacheck .` is 0/0. Depends on: T004
- [ ] T006 Hold the window and name the emptying on the sort button: `decider:Hold(now)` in `Logic/Hooks.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.Hooks` decider and `ns.UI`, research R2 and `specs/008-shift-right-click-empty-bag/data-model.md` § Window hold (`heldTick`), or with the duration recorded by T001; `ns.UI.HoldWindow()` in `UI/Frame.lua`, while `onHook` still hides the default container frames; in `UI/Frame.lua` the sort button's tooltip is `ns.L.EMPTY_CANCEL` when `ns.Sorter.IsEmptying()`, else as before (the busy look needs no change), and the comments that speak only of a sort (tooltip, busy look, `onFrameHide`) say that an emptying counts too. First add the `hooks_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 to `tests/unit/hooks_spec.lua` (existing cases unedited), and that `Apply` works as usual again after the hold. Implements FR-005, FR-015. Done when: the cases pass, `luacheck .` is 0/0, and nothing calls `HoldWindow` yet. Depends on: T005

**Checkpoint**: everything an emptying needs exists and is unit-tested; the game behaves exactly as before.

---

## Phase 3: User Story 1 - Empty a bag with one click (Priority: P1) MVP

**Goal**: With the window open, Shift+right-click on an equipped bag's or the reagent bag's button
moves that bag's items into the other carried bags; every other click stays as it is.

**Independent Test**: With the window open and enough room elsewhere, Shift+right-click an equipped
bag's button: the bag ends up empty, every item is in another carried bag and item totals are
unchanged (quickstart §4 rows 2-7).

- [ ] T007 [US1] Add the click to `UI/BagBar.lua` per `specs/008-shift-right-click-empty-bag/contracts/empty-bag.md` § `ns.BagHover`, `ns.BagBar` and research R1, R2: for each found button with `ns.BagHover.CanEmpty(source)`, `HookScript("PreClick", handler)` in its own `pcall`; the handler returns unless the mouse button is `"RightButton"`, `ns.Compat.OnlyShiftDown()` is true and the window is shown, then calls `ns.UI.HoldWindow()` and after it `ns.Sorter.Empty(source.bag)`. Build the variant recorded by T001 in `specs/008-shift-right-click-empty-bag/research.md` § "Gate results" if it differs (`OnMouseUp`, acting only while the button is still under the mouse; start on the release only, a waiting spell remembered from `OnMouseDown`). Never `RegisterForClicks`, `SetScript` or any other change to the button. Update the file's header comment. First add the `bagbar_spec.lua` cases of `specs/008-shift-right-click-empty-bag/quickstart.md` §1 to `tests/unit/bagbar_spec.lua`; the only existing line that changes is the hook count of a bag button (3 to 4, or the number the variant needs; the backpack stays at 3). The spec's `mockFrame.fire` passes only the frame, so the new cases pass the mouse button through a separate added helper, or call the recorded handlers directly; `fire` itself stays as it is. Implements FR-001, FR-002, FR-003, FR-004, FR-005, FR-020, US1. Done when: the cases pass, `luacheck .` is 0/0, `grep -rn "RegisterForClicks" UI/BagBar.lua` finds nothing. Depends on: T001, T006

**Checkpoint**: the feature works in game for all four stories; quickstart §4 can be tried.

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

**Goal**: Items top up stacks first, then go into a matching specialty bag, then into general space.

**Independent Test**: Put a partial stack, a reagent and an ordinary item in the bag, with a matching
partial stack and a free reagent bag slot elsewhere: the stack is topped up, the reagent is in the
reagent bag, the ordinary item in an ordinary bag or the backpack (quickstart §4 rows 22, 23).

No task of its own: the destination order is part of the planner, T003.

---

## Phase 7: Polish & Cross-Cutting Concerns

- [ ] T008 Update `README.md` and `CHANGELOG.md` per `specs/008-shift-right-click-empty-bag/plan.md` § Documentation changes: in `README.md` the introduction (items move only during a sort or an emptying that the player started, and only inside the carried bags; "Apart from a sort" to match), a new section "Emptying a bag" after "Sorting" with the points the plan lists, the added sentence in "Sorting", and the project layout line; in `CHANGELOG.md` an entry under `[Unreleased]` / Added. Name the buttons in general words, not by their global names. No `## Version:` change and no edit to older specs. Implements FR-023. Done when: no sentence in `README.md` still says that only the sort button moves items, and the described gesture matches what T007 built. Depends on: T007
- [ ] T009 Final offline check of `specs/008-shift-right-click-empty-bag/quickstart.md` §1, recorded with the date in `specs/008-shift-right-click-empty-bag/research.md` under a new section "Offline check results": `luacheck .` reports 0 warnings and 0 errors; `busted` passes. Compare with the fixed start commit `84e211c`, not with `main`: `git diff 84e211c HEAD -- tests/unit/sort_spec.lua tests/unit/sorter_spec.lua tests/unit/hooks_spec.lua` only adds lines; in `tests/unit/bagbar_spec.lua` the only existing line that differs is the hook count of a bag button, everything else is added (`mockFrame.fire` unchanged); the other specs that existed are unchanged except for additions in `tests/unit/baghover_spec.lua`; the files the contract § Project files lists as unchanged are unchanged; `Bagger.toc` gains only `Logic/Empty.lua`. The pickup function `PickupContainerItem` is named in `Compat.lua` only, and `Compat.PickupItem` and `Compat.ClearCursor` are called from `Sorter.lua` only; `UI/BagBar.lua` has no `RegisterForClicks`; `Logic/Empty.lua` uses no WoW API; there is no new global, event, `OnUpdate`, frame, setting or saved value. Fix what fails in the file concerned. Done when: every point is recorded as passed. Depends on: T008
- [ ] T010 In-game checklist (needs the player): ask the player to install the build and run rows 1-31 of `specs/008-shift-right-click-empty-bag/quickstart.md` §4 (Bagger only, script errors on; ruRU, and enUS for row 29 if available), and record each row as PASS, FAIL or N/A with notes and the date in `specs/008-shift-right-click-empty-bag/research.md` under a new section "Checklist results", with the three times and the latency of row 21. A row that cannot be run is N/A with the reason, except rows 30 and 31: they must pass (plan.md § Summary), and if gate G2 click b was postponed in T001 it is run and recorded first; an outcome that needs another variant or a decision of the player is handled as in T001. A failed row gets its own fix task before this one is closed. Verifies FR-001 to FR-023 as far as the client can show them, and SC-001 to SC-007. Done when: every row has a result, none is FAIL, and rows 30 and 31 are PASS. Depends on: T001, T009

---

## Dependencies & Execution Order

### Phase Dependencies

T001 -> T002 -> T003 -> T004 -> T005 -> T006 -> T007 -> T008 -> T009 -> T010. Each task starts when the
one before it is merged. T007 and T010 also use the results of T001 directly.

### User Story Dependencies

| Story | Tasks that build it | In-game rows |
|---|---|---|
| US1 (P1) | T002, T003, T004, T005, T006, T007 | 2-7 |
| US2 (P1) | T002, T003, T004, T005 | 7-18, 24, 30, 31 |
| US3 (P2) | T003, T004 | 19, 20 |
| US4 (P2) | T003 | 3, 22, 23 |

US2 to US4 can be tested on their own in game, but only after T007, because the click starts every run.
FR-021 (the window shows the actual contents) needs no code: the existing refresh does it; row 26 in T010
verifies it.

### Parallel Opportunities

None are planned: the tasks run one after another in one worktree. T005 and T006 do not use each
other's code and touch different files; everything else builds on the task before it.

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
4. **Stop and validate**: quickstart §4 rows 2-13 if the player wants an early look.

### Incremental Delivery

T008 brings the documentation, T009 the final offline check, T010 the player's checklist. The feature
is finished when T010 is closed.

---

## Notes

- Each task leaves `luacheck .` at 0/0 and `busted` green; the specs of a change are in the same task.
- No release in this feature: the changelog entry goes under `[Unreleased]` and `## Version:` in
  `Bagger.toc` is not bumped.
- Tick tasks in this file and move their tickets on the Bagger board as they land (CLAUDE.md).
