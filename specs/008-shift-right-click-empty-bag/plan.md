# Implementation Plan: Empty a Bag with Shift+Right-Click

**Branch**: `008-shift-right-click-empty-bag` | **Date**: 2026-12-24 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/008-shift-right-click-empty-bag/spec.md`

## Summary

With the Bagger window open, Shift+right-click on an equipped bag's or the reagent bag's button on the
game's bag bar moves that bag's items, one at a time, into the other carried bags.

Technical approach: a `PreClick` hook on the five buttons (research R1) reads window, modifiers and
cursor before the game's own click handler runs. It keeps the window from being toggled by that click
(R2) and starts the run. The run is the sort's own state machine and driver with a small "job" passed
in (R3). The new pure `Logic/Empty.lua` plans each move (R4) and checks that each move had exactly the
expected result (R5). While a spell or item effect waits for a target, nothing is picked up (R9). No setting, event, frame or saved value is added.

### Amendment of 2026-12-24: an increment on merged code

T001 to T009 are merged and the feature works in game. The player's test led to three changes (FR-007
step 3, FR-021, FR-024 to FR-027; US4-6/7, US5, US6). They are built **on top of** that code: no merged
task is redone, and nothing below about the click, the run or the stop rules changes.

1. **Backpack last** (R10): one more rule in the planner of `Logic/Empty.lua`.
2. **Steady window** (R11, R12): while an emptying runs, `UI:Refresh` updates the slots in place, as it
   does in combat. `Sorter.lua` asks for the one layout when the run ends, at the only place every
   end passes.
3. **Emptied bag last** (R13): `Sorter.lua` remembers the emptied bag and its size,
   `Layout.Group` puts its slots last. The rule for when this begins and ends is one pure function.

Two gaps in existing code are closed because these requirements need it: a flush in combat did not
redraw the slots (R11; now a requirement of its own, FR-027), and two pending-layout flags could cause two layouts when combat ends (R12).

Files touched: `Logic/Empty.lua`, `Logic/Layout.lua`, `Sorter.lua`, `Inventory.lua`, `UI/Frame.lua`,
`README.md`, `CHANGELOG.md`, four existing specs and one new one. No new client call and no gate (R14).

**Required before implementation** (quickstart §3): gate G1 (what the client does on this click),
and the first line and click a of gate G2 (whether the client can tell an addon that a spell is
waiting). These passed on 2026-12-24 (research § Gate results). Click b of G2, postponed at first, was
reported as passed on the same day (research § Checklist results). The feature is not finished until
checklist rows 30 and 31 pass.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none; WoW Forever 1.60.1, build 71542, `## Interface: 16001`

**Storage**: N/A, `BaggerDB` unchanged

**Testing**: busted, luacheck; client gates and in-game checklist in [quickstart.md](./quickstart.md)

**Target Platform**: WoW Forever client, ruRU and enUS

**Project Type**: single project (the repository root is the addon folder)

**Performance Goals**: a full bag emptied within 15 s (SC-004); one pass over at most ~150 records per
bag or lock event during a run, nothing while idle

**Constraints**: no change to Blizzard's buttons beyond `HookScript`; never in combat; one move at a
time; item-moving calls only in `Compat.lua`, called only from `Sorter.lua`

**Scale/Scope**: 1 new Lua file, 9 changed (2 of them locale files); 3 new and 5 extended specs. Amendment:
5 Lua files changed, about 80 lines; 1 new and 4 extended specs

**Unknowns**: no NEEDS CLARIFICATION. Unverified client behaviour: how a server
refusal looks (R6, handled in both forms); the event when an equipped bag is picked up (checklist
row 18); amendment: whether a bag held on the cursor keeps its slots (row 38), and whether lockdown is
already active when combat stops a run (R12, handled both ways, row 35); whether the client answers a
cooldown question for a slot that is gone without an error (rows 18, 43), and what a click on such a slot
does (row 43).

## Constitution Check

*GATE: passes before research and again after design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS. Gates G1 and G2 passed on 2026-12-24; rows 30 and 31 must pass before the feature is finished. New names: the `PreClick` script, the modifier-key functions and `SpellIsTargeting` / `SpellCanTargetItem`. The functions go through `ns.Compat.OnlyShiftDown` and `ns.Compat.SpellWaiting`, which tolerate missing ones; if the client cannot tell whether a spell is waiting, emptying is unavailable. Moving items uses calls verified by 003. |
| II. Combat-safe, taint-free | PASS. `HookScript` only, on buttons that are not protected (007 G1). No `RegisterForClicks`, no `SetScript`, no replaced global. A run does not start in combat and stops when it begins. The hold only makes Bagger's own reaction to the game's bag calls pause for one frame. No secure frame is touched. |
| III. Non-destructive | PASS. Starts only from the player's click, one move at a time, waits for locks, stops cleanly and never resumes. Refused items are put back at once. Stricter than the sort: each move's result is compared with the expected one, and no item is picked up while a spell or item effect waits for a target. No call to sell, delete, use, equip, mail or bank. |
| IV. Lightweight performance | PASS. Driven by the existing bag and lock notifications, which return at once while idle. No `OnUpdate`, new event or new frame. The refused set is emptied when the run ends. |
| V. Simplicity | PASS. No library, setting or global. One new file, required to keep the logic testable. The run is shared rather than copied. |

Quality gates: pure logic in `Logic/` with busted specs; the checklist covers login/reload (1), in and
out of combat (1, 8, 9), full inventory (19-21), bank/vendor/mail (16) and interrupted runs (9-18, 27, 31).

Post-design re-check: unchanged, all PASS.

**Amendment, checked again before and after its design:**

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS. No new client function or event. |
| II. Combat-safe, taint-free | PASS. Every layout still goes through `UI:Refresh`, which does none in lockdown. New in combat is only the redraw after a flush: the same textures and text the lock event already updates there. |
| III. Non-destructive | PASS. Only the choice between free slots changes. The order of slots in the window moves no item. |
| IV. Lightweight performance | PASS. One layout per run instead of one per move. While no order applies, `LastBag` returns at once; else one pass over the slots per flush. In combat one more redraw per flush. |
| V. Simplicity | PASS. No setting, text, event, frame, global or saved value; three module-local variables. |

The checklist's constitution rows now also include 33 to 35, 39 and 43 (combat) and 42 (sort).

## Project Structure

### Documentation (this feature)

```text
specs/008-shift-right-click-empty-bag/
├── spec.md
├── plan.md              # this file
├── research.md          # R1-R9, amendment R10-R14, gate results
├── data-model.md
├── quickstart.md        # gates §3, in-game checklist §4
├── contracts/empty-bag.md
├── checklists/          # requirements.md, item-safety.md, steady-window.md
└── tasks.md             # /speckit-tasks, not created here
```

### Source Code (repository root)

```text
Bagger.toc               # + Logic/Empty.lua after Logic/Sort.lua
.luacheckrc              # + read_globals: four modifier-key and two spell functions
Logic/Empty.lua          # NEW, pure: Count, NextMoves, RefusedKey, Outcome, NewJob
Logic/Sort.lua           # run: optional job in Start; Outcome, RefusedKey and spell checks; OnTimeout
Logic/Hooks.lua          # decider:Hold
Logic/BagHover.lua       # CanEmpty
Compat.lua               # OnlyShiftDown, SpellWaiting; comments naming the sort as the only caller
Sorter.lua               # Empty, IsEmptying, message prefix, EMPTY_LEFT, env.spellWaiting, watchdog through OnTimeout
UI/BagBar.lua            # PreClick hook on the five buttons
UI/Frame.lua             # HoldWindow; sort button tooltip
Locale/enUS.lua, Locale/ruRU.lua   # EMPTY_* keys
README.md, CHANGELOG.md
tests/unit/              # new: empty_spec, compat_click_spec, locale_spec
                         # extended: sort_spec, sorter_spec, hooks_spec, bagbar_spec, baghover_spec
```

The tree above is what T001 to T009 merged. The amendment touches only:

```text
Logic/Empty.lua          # NextMoves: backpack last among free slots; NEW EmptySize
Logic/Layout.lua         # Group(slots, lastBag)
Sorter.lua               # begin and end of an emptying; NEW LastBag, WindowClosed
Inventory.lua            # Flush in combat redraws; NEW OnLaidOut
UI/Frame.lua             # Refresh waits during an emptying; NEW RefreshContents; OnHide -> WindowClosed
README.md, CHANGELOG.md
tests/unit/              # new: steady_window_spec
                         # extended: empty_spec, layout_spec, sorter_spec, inventory_spec
```

**Structure Decision**: as in 001-007: decisions in `Logic/`, client calls in `Compat.lua` and the
driver `Sorter.lua`, frames in `UI/`. `Sorter.lua` keeps its name although it now drives two kinds of
run; renaming it would touch every caller for no gain.

## Requirement coverage

| Spec | Where |
|---|---|
| FR-001 to FR-005, FR-022 | R1, R2; gate G1; rows 2, 4-6, 14, 28 |
| FR-006 to FR-009 | R4, R5, R6; `empty_spec` (refusals and traded stacks: unit tests only); rows 2, 3, 19-23 |
| FR-010, FR-011 | R3, R6, R9; rows 16, 21, 30, 31 |
| FR-012, FR-013 | R4, R5, R7, R9; gate G2; rows 7-12, 16-18, 24, 30, 31 |
| FR-014, FR-015 | R3, R7; rows 13-15 |
| FR-016 to FR-019 | R7; contract § Locale; rows 7, 8, 19, 20, 29, 30 |
| FR-020, FR-021 | R1, R2; rows 1, 8, 9, 26 |
| FR-023 | below |
| US2-6 | R9; gate G2; row 30 |
| SC-001 to SC-007 | rows 2, 4, 8, 9, 19, 21, 29 |
| FR-007 step 3, US4-6, US4-7, SC-009 | R10; `empty_spec`; row 32 |
| FR-021 (amended), FR-024, US5, SC-008 | R11; `steady_window_spec`, `inventory_spec`; rows 26, 33-35 |
| FR-027, SC-011 | R11; `steady_window_spec` "a flush in combat without an emptying updates every slot and the free-slot count in place" and the case of a bag taken off or put on in combat, `inventory_spec`; rows 35, 43 |
| FR-025, SC-008 | R12; `sorter_spec`, `steady_window_spec`; rows 33, 35, 42 |
| FR-026, US6, SC-010 | R13; `empty_spec`, `layout_spec`, `sorter_spec`; rows 36-42 |

## Documentation changes

- **README**, introduction (FR-023): "Bagger moves items only while a sort that you started with the
  sort button is running" becomes: items move only while a sort started with the sort button, or an
  emptying started with Shift+right-click on a bag button, is running, and only inside the carried
  bags. "Apart from a sort" is changed to match.
- **README**, new section "Emptying a bag" after "Sorting": the gesture and that the window must be
  open, where items go, what the message about items left behind means, what stops a run (a spell or item effect waiting for
  a target included), that a click
  on the sort button or a bag button stops it, and that the backpack and keyring are not included.
  "Sorting" gains: an emptying click also stops a sort. Project layout: `Logic/` names sorting and
  emptying.
- **CHANGELOG**, `[Unreleased]` / Added. The version bump belongs to the release.
- Older specs are not edited. This feature's spec § Assumptions records what it narrows (007 FR-016,
  SC-007) and extends (003 FR-013).

Amendment (FR-023 again; the two files already describe the merged behaviour):

- **README**, "Emptying a bag": the sentence on where items go says that the backpack's free slots are
  used last, so that room for the bag itself is left there if possible. New points: during an emptying the
  slots stay where they are and only their contents change, and the window is rearranged once at the end;
  the slots of an ordinary bag that was emptied completely are shown last among the empty slots until the
  window is closed, something is put into the bag, the bag is taken off or replaced, or another bag is
  emptied; "separate groups" clicked during an emptying shows when it ends.
- **README**, "The window": the sentence on the empty slots coming last points to that exception.
- **CHANGELOG**, `[Unreleased]` / Added: the emptying entry is corrected in place, because it was never
  released: backpack last, steady window, emptied bag's slots last. `[Unreleased]` / Fixed: when the bags
  change in combat, the slots shown and the free-slot count now follow at once instead of after combat (FR-027).

## Notes for /speckit-tasks

- **Amendment** (new tasks after T009; T010 then depends on them): `Logic/Empty.lua` and
  `Logic/Layout.lua`, with the seven changed cases (four of them in `sorter_spec.lua`) -> `Sorter.lua`
  -> `Inventory.lua` -> `UI/Frame.lua` with `steady_window_spec.lua` -> README and CHANGELOG ->
  offline check -> T010. `UI/Frame.lua` comes after the other two, because holding the layout without
  the call at the end of a run would leave the window in its old order, and it calls their new functions.
- The rest of this section is about T001 to T010 as first planned.
- Order: gates G1 and G2 (player; click b of G2 may follow later, see Summary) -> `Logic/Sort.lua` job support -> `Logic/Empty.lua` -> `Sorter.lua` and
  locale -> `Compat`, `Hooks`, `BagHover` additions -> `UI/Frame.lua` -> `UI/BagBar.lua` last, so no
  merged build can start a run before the stop rules and the hold exist -> README, CHANGELOG ->
  checklist §4.
- US1 needs the whole chain. US2 is the shared run plus `Outcome`, `OnTimeout` and the
  waiting-spell check; US3 is
  `EMPTY_LEFT`; US4 is the planner's destination order.

## Risks

- **The game acts on this click in an unexpected way**: settled by gate G1 (research § Gate
  results): `PreClick` comes before the game's bag calls, in the same tick.
- **Regressing the sort**: existing sort specs stay unedited; a prototype passed them all (R3);
  checklist row 27.
- **The client does not report a waiting effect**: gate G2; click b was reported as
  passed, and the risk is closed when rows 30 and 31 pass. Without a reliable answer emptying is not offered, because disenchanting the wrong item cannot be undone (R9).
- **The sort has no waiting-spell check.** Its rules stay as they are (spec § Assumptions), so a sort
  started or running while an effect waits is probably exposed to the same danger. A separate fix is worth
  considering.
- **The sort has an unbounded wait.** When it has dropped a refused move and the next slot is locked, it
  waits without a watchdog. Emptying gets its own watchdog there (contract § `ns.Sort`); the sort keeps
  its behaviour here. A separate fix is worth considering.
- **Server-side refusals** cost 3 seconds each, at most twice per item and bag (R6). If row 21 or 23 shows this happening
  regularly, the accept rule for that bag is wrong and must be corrected.
- **Two stacks of one item that do not combine** trade places (R5, allowed by FR-006 and FR-008). At
  most once per item and bag, except when the moved stack is full: that trade looks exactly like a
  top-up and may happen again with another partial stack in that bag. No loss either way.

Amendment:

- **The window stays held.** If the end of a run were missed, the window would keep its old order. Every
  end passes one function (R12), `UI:Refresh` asks the run itself instead of a flag of its own, and the
  watchdog ends every run. `sorter_spec` covers each kind of end.
- **Regressing the sort's display.** The only condition added is `IsEmptying()`, false for a sort. No
  sort case changes; row 42.
- **Four `sorter_spec` cases must change** although the first plan allowed none: they check an emptying
  and expect the backpack first (R10). They change in the expected destination only.
- **Combat display changes slightly for everyone**: loot in combat now shows at once in the slots already
  placed. The player approved this as FR-027 (SC-011). Rows 35 and 43.
- **A swap with, or a trade of places between, empty ordinary bags of the same size is not noticed**
  (R13). Accepted by the spec, harmless.
- **`UI/Frame.lua` has had no unit specs.** `steady_window_spec` covers its refresh with a stub client;
  how it looks can only be judged in rows 33 to 43.

## Complexity Tracking

No constitution violations; nothing to justify.
