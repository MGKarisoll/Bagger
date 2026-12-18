---

description: "Task list for 002-keyring-separate-section"
---

# Tasks: Keyring as a Separate Section

**Input**: Design documents from `/specs/002-keyring-separate-section/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/layout-and-legend.md, quickstart.md

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §3) for everything that needs the client. Tests are written before
the code they cover and must fail first.

**Organization**: Grouped by user story. Paths are relative to the repository root (the addon folder).
No setup phase: the project, tooling and test harness exist from feature 001.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: US1, US2 or US3 (spec.md)

---

## Phase 1: Foundational (Blocking Prerequisites)

**Purpose**: Mark which BagSlot records belong to the keyring. Every user story depends on it.

- [ ] T001 Tag keyring slots: in `Inventory.lua` `ScanBag` set `rec.keyring = (bag == ns.Compat.KeyringBag())` next to `specialty` (`data-model.md` BagSlot.keyring: true only for the keyring bag, boolean on every record, set on every scan); add the matching cases to `tests/unit/inventory_spec.lua` first (keyring records `keyring == true` and `specialty == true`, carried bags `keyring == false`, no keyring client gives all `false`)

**Checkpoint**: `luacheck .` and `busted` pass; records carry the flag.

---

## Phase 2: User Story 1 - Keyring is always its own section (Priority: P1) MVP

**Goal**: The keyring slots form one block on its own row with a gap, after all carried-bag slots, in flat and separate-groups modes (FR-001..FR-005, FR-009, FR-010, FR-012).

**Independent Test**: With keys and "separate groups" off, then on, the block (keys first, then the keyring's empty slots) sits on a new row after the bag slots, identically in both modes (quickstart K1-K5, K11).

### Tests for User Story 1

- [ ] T002 [US1] In `tests/unit/layout_spec.lua` add `Layout.Group` cases (must fail first): keyring slots appear only in a final `KEYRING` section (`data-model.md` CategorySection.block is `true`), keys before empty keyring slots, after `EMPTY`; `EMPTY` and category sections hold no keyring slot; no `KEYRING` section without keyring slots; a pinned item in the keyring is in `PINNED` only
- [ ] T003 [US1] In `tests/unit/layout_spec.lua` add `Layout.Compute` and `Layout.ColumnsFor` cases (must fail first): the block starts on a new row with `groupGap` in flat and in separate mode, with identical offsets inside the block in both modes, starts at column 1 and is not padded to a full row, gets no gap when it is the first visible content, width covers the block; `ColumnsFor(total, separate, blockSlots)` includes the block's rows and extra group and equals the 001 result when `blockSlots` is 0 or omitted. Depends on T002 (same file)

### Implementation for User Story 1

- [ ] T004 [US1] In `Logic/Layout.lua` `Layout.Group` build the final `KEYRING` section from slots with `keyring == true` (`data-model.md` BagSlot.keyring, CategorySection.block) per `contracts/layout-and-legend.md`: keys in bag order then empty keyring slots, `block = true`, removed from category and EMPTY sections, omitted when empty, pinned items still go to PINNED. Makes T002 pass. Depends on T001, T002
- [ ] T005 [US1] In `Logic/Layout.lua` make `Layout.Compute` lay out a section with `block == true` on a new row with `groupGap` above it in both modes (CategorySection.block in `data-model.md`; close the flat grid's last row first, no gap when first content), update the width calculation, and add the optional `blockSlots` argument to `Layout.ColumnsFor` (called by `Compute` with the block size). Makes T003 pass. Depends on T003, T004
- [ ] T006 [US1] Read `UI/Frame.lua` `layoutAll` against `contracts/layout-and-legend.md` § Unchanged and confirm the `positions[i]` indexing needs no change with a trailing block section; change `UI/Frame.lua` only if it does, and update the header comments of `Logic/Layout.lua` to name the block rule. Depends on T005

**Checkpoint**: US1 works on its own: `busted` green, quickstart K1-K5 and K11 are ready for the in-game run.

---

## Phase 3: User Story 2 - Keyring block is identified and counted correctly (Priority: P2)

**Goal**: A text-only "Keyring" legend entry names the block; the free-slot count, the dimming and the key colour are untouched (FR-006..FR-008).

**Independent Test**: Open the legend with a keyring present: a "Keyring" row without a swatch appears; the footer ignores empty keyring slots (quickstart K6-K8).

- [ ] T007 [P] [US2] Add the locale key `KEYRING_SECTION` to `Locale/enUS.lua` ("Keyring") and `Locale/ruRU.lua` ("Связка ключей"), following the existing key style
- [ ] T008 [P] [US2] In `tests/unit/legend_spec.lua` add `Legend.Rows(categories, hasKeyring)` cases (must fail first): with `hasKeyring` true the last row is `{ key = "KEYRING", labelKey = "KEYRING_SECTION" }` with no `color`; with false or nil the rows equal the 001 result
- [ ] T009 [US2] In `UI/Legend.lua` extend `Legend.Rows` with the `hasKeyring` argument and make the frame code draw the keyring row as text only (no swatch) as the LAST row of the panel, below the dimmed specialty-slot row (contracts/layout-and-legend.md § `ns.Legend`), shown or hidden on every `Toggle` from `ns.Compat.KeyringBag() ~= nil`, resizing the panel. Makes T008 pass. Depends on T007, T008
- [ ] T010 [P] [US2] In `tests/unit/inventory_spec.lua` add a case that `FreeAndTotal` does not change when keyring slots (empty or occupied) are present, and that a key's `category` is still its own classification (Miscellaneous), not altered by the block (FR-007, FR-008)

**Checkpoint**: US1 and US2 both work; quickstart K6-K8 ready.

---

## Phase 4: User Story 3 - Characters without a keyring are unaffected (Priority: P3)

**Goal**: No keyring means exactly the 001 window (FR-009).

**Independent Test**: A client with no keyring shows no extra row, gap or legend entry (quickstart K1 variant, SC-004).

- [ ] T011 [US3] In `tests/unit/layout_spec.lua` and `tests/unit/legend_spec.lua` add regression cases: with no keyring slots `Group`, `Compute` and `ColumnsFor` return exactly the 001 results in both modes, and `Legend.Rows` has no keyring row; fix any difference found in `Logic/Layout.lua` or `UI/Legend.lua`. Depends on T005, T009

**Checkpoint**: All stories pass their unit tests.

---

## Phase 5: Polish & Cross-Cutting Concerns

- [ ] T012 [P] Update the superseded 001 text with pointers to feature 002 (notes only, no rewrite of 001 behaviour): in `specs/001-combined-bag-categories/spec.md` add a note under FR-014 and FR-019 pointing to `specs/002-keyring-separate-section/spec.md`; in `specs/001-combined-bag-categories/quickstart.md` rows 33-34 replace the "inside the Miscellaneous group / Empty area" expectation with a pointer to quickstart K1-K5 of feature 002, and in row 9 add the "Keyring" legend row; in `specs/001-combined-bag-categories/data-model.md` (§ BagSlot, § CategorySection section order, § Layout `ColumnsFor` worst case) and `specs/001-combined-bag-categories/contracts/modules.md` (`ns.Layout.Group`, `ColumnsFor`, `ns.Legend.Rows`) add a one-line "amended by 002" note linking `specs/002-keyring-separate-section/data-model.md` and `contracts/layout-and-legend.md`
- [ ] T013 [P] Add an `## [Unreleased]` entry to `CHANGELOG.md` for the separate keyring block and the legend entry (no version bump in this feature)
- [ ] T014 Run `luacheck .` (0 warnings, 0 errors) and `busted` (all green); report if either tool is missing. Depends on T001-T013
- [ ] T015 In-game verification (needs the user): run `specs/002-keyring-separate-section/quickstart.md` §3 K1-K13 on the WoW Forever client (ruRU), record the results and any failure in `specs/002-keyring-separate-section/research.md` under "Checklist results" and add the outcome to the `CHANGELOG.md` entry. If K4 fails (a single key added or removed with nothing else moving does not update the block until another bag changes), the cause is the open 001 item R14-event (`BAG_UPDATE` for the keyring bag): stop, record it in research.md, and raise it with the user as a new task; do not tick T015. Depends on T014

---

## Dependencies & Execution Order

- T001 blocks every story.
- US1: T002 → T003 (same file) ; T004 after T001+T002 ; T005 after T003+T004 ; T006 after T005.
- US2 needs T001 only for data; its tests/locale (T007, T008, T010) can start right after T001, in parallel with US1. T009 after T007+T008.
- US3 (T011) after T005 and T009.
- Polish T012, T013 any time after the code they describe; T014 after all; T015 last.

### Parallel Opportunities

- After T001: T007, T008, T010 (different files) while T002-T006 run.
- T012 and T013 together.

## Implementation Strategy

- **MVP = Phase 1 + User Story 1** (T001-T006): the block works; the legend entry and regression tests follow.
- Per CLAUDE.md, one branch and one ticket per task (`002-TXXX-short-description`), PR per task with auto-merge.
