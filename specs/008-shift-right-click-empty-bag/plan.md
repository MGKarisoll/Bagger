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

**Required before implementation** (quickstart §3): gate G1 (what the client does on this click),
and the first line and click a of gate G2 (whether the client can tell an addon that a spell is
waiting). These passed on 2026-12-24 (research § Gate results). Click b of G2 needs an item or spell
that waits for a target; it is postponed, but the feature is not finished until checklist rows 30
and 31 pass. If a
gate shows no safe route, the question goes back to the player (FR-022).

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

**Scale/Scope**: 1 new Lua file, 9 changed (2 of them locale files); 3 new and 5 extended specs

**Unknowns**: no NEEDS CLARIFICATION. Unverified client behaviour: whether a waiting effect is reported (G2 click b); how a server
refusal looks (R6, handled in both forms); the event when an equipped bag is picked up (checklist
row 18).

## Constitution Check

*GATE: passes before research and again after design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS. Gate G1 and G2 (first line and click a) passed on 2026-12-24; click b of G2 is postponed, and rows 30 and 31 must pass before the feature is finished. New names: the `PreClick` script, the modifier-key functions and `SpellIsTargeting` / `SpellCanTargetItem`. The functions go through `ns.Compat.OnlyShiftDown` and `ns.Compat.SpellWaiting`, which tolerate missing ones; if the client cannot tell whether a spell is waiting, emptying is unavailable. Moving items uses calls verified by 003. |
| II. Combat-safe, taint-free | PASS. `HookScript` only, on buttons that are not protected (007 G1). No `RegisterForClicks`, no `SetScript`, no replaced global. A run does not start in combat and stops when it begins. The hold only makes Bagger's own reaction to the game's bag calls pause for one frame. No secure frame is touched. |
| III. Non-destructive | PASS. Starts only from the player's click, one move at a time, waits for locks, stops cleanly and never resumes. Refused items are put back at once. Stricter than the sort: each move's result is compared with the expected one, and no item is picked up while a spell or item effect waits for a target. No call to sell, delete, use, equip, mail or bank. |
| IV. Lightweight performance | PASS. Driven by the existing bag and lock notifications, which return at once while idle. No `OnUpdate`, new event or new frame. The refused set is emptied when the run ends. |
| V. Simplicity | PASS. No library, setting or global. One new file, required to keep the logic testable. The run is shared rather than copied. |

Quality gates: pure logic in `Logic/` with busted specs; the checklist covers login/reload (1), in and
out of combat (1, 8, 9), full inventory (19-21), bank/vendor/mail (16) and interrupted runs (9-18, 27, 31).

Post-design re-check: unchanged, all PASS.

## Project Structure

### Documentation (this feature)

```text
specs/008-shift-right-click-empty-bag/
├── spec.md
├── plan.md              # this file
├── research.md          # R1-R9, gate results
├── data-model.md
├── quickstart.md        # gates §3, in-game checklist §4
├── contracts/empty-bag.md
├── checklists/requirements.md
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

## Notes for /speckit-tasks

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
- **The client does not report a waiting effect**: gate G2; click b is postponed, so this
  risk stays open until rows 30 and 31 pass. Without a reliable answer emptying is not offered, because disenchanting the wrong item cannot be undone (R9).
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

## Complexity Tracking

No constitution violations; nothing to justify.
