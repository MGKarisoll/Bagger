# Implementation Plan: Sort Bags Button

**Branch**: `003-sort-bags-button` | **Date**: 2026-12-19 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/003-sort-bags-button/spec.md`, including its
Clarifications of 2026-12-19. Second planning pass: the first draft was re-checked against the
spec, the constitution and the code (see "Changes from the first draft" at the end).

## Summary

Add a title-bar button with the default bag clean-up icon that runs Bagger's own sort: it merges
partial stacks, moves matching items into specialty bags, and physically rearranges the
general-purpose bags and each specialty bag into one fixed order (Hearthstone, then categories in
the window's order, empty slots last; inside a group: quality, item type, item subtype, item ID,
stack size). A second click cancels a running sort.

Technical approach (research R1-R15): a pure planner `ns.Sort` returns the next move (a batch of
one by default) from the current scan and keeps no plan between moves; a small WoW-facing driver
`ns.Sorter` performs that move through `ns.Compat.PickupItem`, waits for the bag update and the
unlock that `ns.Inventory` already handles, then asks for the next move. A run starts only from the
click, refuses combat, and stops (never resumes) on combat, a player's item action, a change in the
bags it did not make, a closed window, a vendor/bank/mail/trade change, unloaded item data, a
refused drop, a timeout or no progress. No saved setting.

**The feature was gated on in-game checks G1 and G2** (quickstart §3). Both passed on 2026-12-19
and G3-G8 were run on 2026-12-20 (research.md § Gate results), so implementation may proceed. The
gate was: the
item-pickup function must exist and must be callable several times after one click. If either
fails, stop and return to the user before implementing (spec Assumptions); they are the first
tasks. G3-G8 choose between fallbacks and do not block. G9 is needed only before `BATCH` is raised.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none (no third-party libraries; WoW Forever 1.60.1, Interface 16001)

**Storage**: N/A - no SavedVariables change (`BaggerDB` schema stays at version 2)

**Testing**: busted (`tests/unit/sort_spec.lua`, `sorter_spec.lua` and `compat_pickup_spec.lua`
new; `inventory_spec.lua`, `layout_spec.lua` and `core_spec.lua` extended), luacheck; in-game checklist for everything
that touches the client

**Target Platform**: WoW Forever client 1.60.1 (ruRU and enUS)

**Project Type**: single project (WoW addon; repository root is the addon folder)

**Performance Goals**: one planning pass (a sort of at most ~150 slot records) per settled move;
no `OnUpdate`; no noticeable freeze (SC-006); a full inventory sorted within 15 s (SC-003, at
risk: research R8, measured by S12)

**Constraints**: one move at a time by default (`ns.Sort.BATCH = 1`), event-driven; never in
combat; never on the keyring, bank or gear; never out of a specialty bag or into a bag that does
not accept the item; nothing left on the cursor; order by numbers only (no localized text); the
pickup and clear-cursor calls live only in `Compat.lua` and are called only from `Sorter.lua`

**Scale/Scope**: up to 5 carried bags; 2 new Lua files, 5 changed Lua files, 2 locale files,
`.toc`, `.luacheckrc`, 3 new and 3 extended test files, README, CHANGELOG, notes in 001 `spec.md`
and 001 `data-model.md`

**Unverified client behaviour (gates, quickstart §3)**: G1 pickup and cursor functions exist;
G2 several moves after one click, cursor empty after a pair; G3 button atlas/icon; G4 interaction
events register; G5 `GetItemInfo` stack size; G6 dropping a full stack on a partial stack of the
same item; G7 `C_Item.GetItemFamily` / `GetItemFamily` and bag families; G8 `ClearCursor` returns a picked-up item;
G9 two moves issued in the same frame (only before `BATCH` is raised)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS with gates. New client names: `PickupContainerItem` (both forms), `CursorHasItem` / `GetCursorInfo`, `ClearCursor`, `C_Item.GetItemFamily` (global `GetItemFamily` as the fallback), the 3rd and 8th returns of `GetItemInfo`, `SetNormalAtlas` and the atlas lookup, four pairs of interaction events. Each is feature-checked or `pcall`-registered with a working fallback, all of them except the event names are routed through `ns.Compat` (the atlas lookup included: `ns.Compat.HasAtlas`), and each has a `/run` check (G1-G9). Nothing Retail-only is assumed. The feature is not done until the gates are run in game. |
| II. Combat-safe, taint-free | PASS - a run cannot start in combat and stops at `PLAYER_REGEN_DISABLED`. The sort button is an ordinary non-secure button; the sorter moves, shows or hides no secure frame; no Blizzard function is hooked or replaced. Re-layout after each move goes through the existing `Refresh` path, which already defers in combat. Item buttons are untouched. |
| III. Non-destructive | PASS - this is the sorting case the principle describes. Starts only from the player's click; one move at a time; waits on locked slots (`ITEM_LOCK_CHANGED`); stops cleanly on combat and on vendor/bank/mail/trade opening or closing, and never resumes. "Never in an unknown state": a move is two pickup calls in one frame on carried-bag slots; if the game refuses the drop the item is put back in the same call (R13), so nothing is ever left on the cursor; item totals are invariant (data-model § Invariants). "Within one hardware event, no unattended actions": every run is one click's work, bounded by a step limit and a 3 s watchdog, and G2 checks that the client permits it. No sell, delete, use, equip, mail or trade call exists. |
| IV. Lightweight performance | PASS - driven by the existing `BAG_UPDATE_DELAYED` flush and `ITEM_LOCK_CHANGED`; one `C_Timer.After` watchdog per wait; no `OnUpdate`, no new frames per run, no cache. Per move: one sort of at most ~150 records and two reused arrays for the content record (R15); nothing grows with play time. |
| V. Simplicity | PASS - no library, no setting, no new global (the button is a field of `BaggerFrame`). Two new files: pure logic and its driver. One fixed order (FR-007e). No custom rules, undo, bank, slash command or automatic re-ordering (spec: out of scope). |

**Quality gates (constitution § Development Workflow)**: `luacheck` clean and `busted` green after
every Lua change (quickstart §1); pure logic in `Logic/Sort.lua` and `Logic/Layout.lua`, unit-tested
outside the client; in-game checklist (quickstart §4) covers login/reload without errors (S18),
the window in and out of combat (S8, S9), a full inventory (S12), bank/vendor/mail (S14) and an
interrupted sort (S7, S9, S10, S13).

**Post-design re-check** (after Phase 1, the clarifications of 2026-12-19 and this second pass):
unchanged, all PASS with `ns.Sort.BATCH = 1`. Specialty bags, the cancel click, the refused-drop
recovery (with the skip of a refused specialty-bag move) and the `CHANGED` stop add no new
principle concern; the last two tighten Principle III.
No violation needs justifying today; one conditional deviation is recorded under Complexity
Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/003-sort-bags-button/
├── plan.md
├── research.md               # R1-R15
├── data-model.md
├── quickstart.md             # §3 gates G1-G9, §4 in-game checklist S1-S21
├── contracts/
│   └── sort.md               # ns.Sort, ns.Sorter; amendments to Compat, Inventory, Layout, UI, Locale
├── checklists/requirements.md
└── tasks.md                  # /speckit-tasks (not created by /speckit-plan)
```

### Source Code (repository root)

```text
Bagger.toc               # add Logic/Sort.lua (after Logic/Layout.lua) and Sorter.lua (after Inventory.lua)
Logic/Sort.lua           # NEW, pure: Sortable, Accepts, Less, NextMoves, NewRun (state machine)
Logic/Layout.lua         # Group: general-purpose slots before specialty slots inside a category section (R14)
Sorter.lua               # NEW, WoW-facing: Start/Stop, performs moves, cursor check, watchdog, stop events, messages
Compat.lua               # PickupItem, HasPickup, CursorBusy, ClearCursor, HasItemFamily, HasAtlas; facts.maxStack, facts.itemFamily, quality fallback
Inventory.lua            # rec.family; notify ns.Sorter after Flush and after ITEM_LOCK_CHANGED
UI/Frame.lua             # BuildSortButton, UpdateSortButton; OnHide stops a run
Core.lua                 # export Say; login step Sorter.RegisterEvents; HasPickup / HasItemFamily in /bagger debug
Locale/enUS.lua, Locale/ruRU.lua   # SORT, SORT_BUTTON, SORT_CANCEL, SORT_STOP_* (incl. COMBAT_STARTED)
.luacheckrc              # add "Sorter.lua" to the addon file list; new read_globals: PickupContainerItem,
                         # CursorHasItem, GetCursorInfo, ClearCursor, GetItemFamily, C_Item, C_Texture, GetAtlasInfo
tests/unit/sort_spec.lua           # NEW
tests/unit/sorter_spec.lua         # NEW (Sorter.lua with stubs: pickup pairs, messages, idle early-out, refused drop, watchdog, events)
tests/unit/core_spec.lua           # extended (Say export, debug flags, login step Sorter.RegisterEvents)
tests/unit/compat_pickup_spec.lua  # NEW (PickupItem resolution, CursorBusy, ClearCursor, HasAtlas, maxStack, itemFamily, quality)
tests/unit/inventory_spec.lua      # extended (rec.family, sorter notifications)
tests/unit/layout_spec.lua         # extended (order inside a category section)
README.md, CHANGELOG.md
specs/001-combined-bag-categories/spec.md   # note on FR-006: superseded for the sort (research R9)
specs/001-combined-bag-categories/data-model.md   # note on CategorySection order (research R14)
```

**Structure Decision**: keep the 001 structure. Everything that decides *what* to move is in
`Logic/Sort.lua` (no WoW API, unit-tested, including the run's state machine); `Sorter.lua` sits at
the root next to `Inventory.lua` because it calls the client, and is unit-tested with stubs like
`Inventory.lua`. The pickup and clear-cursor calls
stay inside `Compat.lua`.

## Requirement coverage

| Spec | Where it is met |
|------|-----------------|
| FR-001 to FR-003, FR-013 | research R7, R11; contract § `ns.UI`, § Locale; S1, S2, S7 |
| FR-004, FR-011, FR-012 | research R6, R15; contract § `ns.Sort` run, § `ns.Sorter`; S8-S14, S16. The reasons `NOT_READY`, `TIMEOUT` and `UNAVAILABLE` cannot be produced on demand in game: unit tests only (`sort_spec.lua` for the run, `sorter_spec.lua` for the watchdog and messages) |
| FR-005, FR-005a, FR-005b | research R10, R12, R13; data-model § Sortable slot and regions, § Move; S15, S15a. A refused move into a specialty bag cannot be produced on demand in game: unit tests only (`sort_spec.lua` for `OnRefused`, `sorter_spec.lua` for the cursor check and `ClearCursor`) |
| FR-006, FR-007, FR-007a to FR-007c, FR-007e | research R4, R5; data-model § Sort order; S3, S6, S6a, S20 |
| FR-007d, US4-6, edge case "both kinds of bags" | research R14; contract § `ns.Layout`; S6b, S15b, S15c, S17 |
| FR-008 | research R3, R10; data-model § Move (merge); S5 |
| FR-009, SC-002 | research R1, R9, R13; data-model § Invariants; quickstart §1 grep; S14, S21 |
| FR-010, SC-003 | research R2, R8; Complexity Tracking below; S12 |
| FR-014 | research R2 (the sorter plans from the scan the window shows); S17 |
| SC-001 | research R2, R3 (a run goes on by itself until nothing is left to move); S3 |
| SC-004, SC-007, SC-008 | unit tests in quickstart §1; S4, S6, S6a. FR-007c with several pinned copies: unit tests only |
| SC-005, SC-006 | S8, S9, S12, S18 |

## Complexity Tracking

No constitution violation in the design as planned (`BATCH = 1`).

**Conditional deviation, approved in principle by the user (spec § Clarifications, FR-010)**: it
applies only if the in-game measurement S12 misses SC-003. Before `BATCH` is raised, gate G9 must
pass and this table must be confirmed with the measured numbers. `BATCH` never exceeds 8; if S12
still misses at 8, the target goes back to the user (spec FR-010).

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| Principle III "one step at a time": several moves per update (`BATCH > 1`) | SC-003 (15 s for a full inventory) outranks strict one-at-a-time moving by the user's decision | One move per update, if S12 shows it cannot reach 15 s. Safety is kept by: no shared slots in a batch, pickup pairs in one frame, the cursor check after every pair (a refused drop ends the batch), waiting for all locks and a settled scan, unchanged stop rules and item-total invariant |

## Notes on earlier documents

- README ("Bagger never acts on your items: it does not sort ... move") and 001 FR-006 are
  superseded for this one action; both get updated wording: items move only while a sort the
  player started with the button is running.
- 001's offline grep check (no `PickupContainerItem` in the addon) becomes: the name appears in
  `Compat.lua` only (quickstart §1).
- 001 `data-model.md` § CategorySection: a category section is no longer in plain bag order when
  a specialty bag sits between general-purpose bags (research R14).

## Changes from the first draft (second planning pass, 2026-12-19)

Kept: the planner/driver split, R1-R12, gates G1-G7, `BATCH = 1` with the conditional deviation.
Fixed or added:

1. **Refused drop (new R13, gate G8)**: the draft assumed a pickup pair always empties the cursor.
   A drop the game refuses would have left an item on the cursor. The sorter now checks the cursor
   after each pair, puts the item back and stops.
2. **Player uses an item / loot arrives (new R15, reason `CHANGED`)**: the draft only noticed
   pick-ups (lock events); spec US3-3 also names "uses". A change outside the move now stops the
   run.
3. **Window order inside a group (new R14, `Logic/Layout.lua`)**: the spec's edge case (general
   bags first, then specialty bags) was not planned; without it US4-6 fails when a specialty bag
   sits in a middle slot.
4. **Waiting logic (R2, contract run)**: the draft could hang until the watchdog when the bag
   flush came before the unlock, and could report a false `STUCK` when an unrelated flush came
   while the move's slots were still locked. The run now needs both events, in either order, and
   checks "locked" before "unchanged". A plan that needs a locked slot is retried at the unlock.
5. **Readiness (R5, data-model)**: the draft let a missing quality or subclass count as 0 and used
   `slot.pending`, which a quest item without a class ID passes. The spec forbids guessing: all
   four ordering facts must be known.
6. **Equipped-gear lock events** (no bag slot) now stop the run as a player action.
7. **`.luacheckrc`**: `Sorter.lua` must be added to the addon file list (the draft listed only new
   globals); `Flush` notifies the sorter only when it rescanned a bag.
8. Document slips: gate range "G1-G6" (now G1-G8), G7 listed before G6, missing `SORT_CANCEL` in
   the plan's locale list, hardware-event clause of Principle III not addressed in the check.

## Changes after the analysis of 2026-12-19

Document fixes only; no design decision was reversed.

1. Gate G9 added (two moves in one frame), required before `BATCH` is raised; `BATCH` is capped at 8.
2. S12 is now a defined procedure (full general-purpose bags, shuffle, 3 runs, slowest counts).
3. G3 also checks the broom icon; which art the button uses is fixed from the G3 result
   (research R7), because a missing texture cannot be detected at run time.
4. The atlas lookup goes through `ns.Compat.HasAtlas` (CLAUDE.md hard rule 1).
5. Busy look defined for the text fallback button; state and reason names aligned across documents.
6. Coverage table: SC-001 added; unit-test-only items named. Changed Lua file count corrected to 5.

7. Four decisions by the user, recorded in spec § Clarifications:
   - the window always shows a group's general-purpose slots before its specialty slots
     (spec FR-007d now names this; research R14 unchanged);
   - a move into a specialty bag that the game refuses is skipped for the rest of the run and the
     rest is sorted (research R10, R13; `run:OnRefused`, the `refused` set);
   - using an item that is not consumed is not detected and need not stop the sort (research R15);
   - combat starting during a sort has its own reason and message, `COMBAT_STARTED`.

## Changes after the second analysis (with tasks.md, 2026-12-19)

1. `Sorter.lua` gets a unit spec with stubs (`tests/unit/sorter_spec.lua`, task T037, extended in
   T021 and T022): the watchdog, the refused-drop recovery, the messages and the event mapping
   cannot be produced in game and were otherwise verified nowhere.
2. The sort button (T018) is built after the stop rules (T021, T022), so no merged build can start
   a sort without them.
3. The sorter's two notifications return at once when no run is active (Principle IV).
4. Gate G5 (stack size) is needed before the Compat tasks, not only before merging.
5. The file lists above now include `sorter_spec.lua`, `core_spec.lua` and 001 `data-model.md`.
