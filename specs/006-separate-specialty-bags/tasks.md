---

description: "Task list for 006-separate-specialty-bags"
---

# Tasks: Specialty Bags as Separate Sections

**Input**: Design documents from `/specs/006-separate-specialty-bags/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R8), data-model.md, contracts/specialty-blocks.md, quickstart.md (gates G1-G3, checklist B1-B19)

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. Every code task changes
its spec in the same task, test first, so that `luacheck .` and `busted` are green at the end of
each task: every task is one branch and one PR (CLAUDE.md § Task tracking) and must be mergeable
on its own.

**Organization**: Grouped by user story, in priority order (US1 P1, US2 P2, US3 P3). Paths are
relative to the repository root (the addon folder). No setup phase: the project, tooling and test
harness exist from feature 001. Run `luacheck .` and `busted` after every Lua change (CLAUDE.md).

**Gates do not block**: T001-T004 are run by the user in game; the user may run them in one session in any order, but their records land in `research.md` one task at a time, in numeric order. Only T012 (the final kind table and
locale keys) uses the results of G1-G3, and T016 uses the record of T004. Until T012 the kind table
is the initial one of research R2; a kind the client does not report is harmless, and a bag of an
unknown kind shows "Specialty bag". Polish (T013-T015) does not wait for T012; T015 is repeated
after T012, and T016 needs T012.

**Terms**: an "ordinary bag" is a general-purpose bag, i.e. its slot records have
`specialty ~= true` (spec Key Entities); a specialty bag has `specialty == true` and
`keyring ~= true` (the keyring keeps its own block).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: US1, US2 or US3 (spec.md)

---

## Phase 1: Client Gates (in game, needs the user)

**Purpose**: Find out which specialty-bag kinds this client has and which family bits they report
(FR-009b), and record the sort result before the update for checklist row B14. The addon does not
have to be changed for any of them.

- [X] T001 Gate G1 (needs the user): ask the user to run G1 of `specs/006-separate-specialty-bags/quickstart.md` §3 in game (out of combat, twice if class/subclass print `nil`) and paste the five printed lines; record them with the date in `specs/006-separate-specialty-bags/research.md` under a new section "Gate results": for each carried bag its ID, family and item class/subclass, and whether bag 5 is the reagent bag with family 0 (as in 003). If unanswered: nothing changes until T012
- [X] T002 Gate G2 (needs the user): ask the user to run G2 of `specs/006-separate-specialty-bags/quickstart.md` §3 and paste every line that prints a name; record in `specs/006-separate-specialty-bags/research.md` § "Gate results" which container (class 1) and quiver (class 11) subclasses the client has, by number, and which kinds of the research R2 table they correspond to (the names are for reading only; the code never uses them). If unanswered: nothing changes until T012
- [X] T003 Gate G3 (needs the user): ask the user to run G3 of `specs/006-separate-specialty-bags/quickstart.md` §3 twice and paste the second run's lines; record in `specs/006-separate-specialty-bags/research.md` § "Gate results" the family bit of each sample bag and which bags the client does not know (`nil` on both runs), compared with the expected values listed in quickstart §3. If unanswered: nothing changes until T012
- [X] T004 Record the sort before the update (needs the user): ask the user, while the released version 0.2.2 is still installed, to set up a mixed inventory (items that fit the reagent bag and other specialty bags among them), write down or screenshot the content of every bag, press Sort, and screenshot the result and every bag's content again; note the date in `specs/006-separate-specialty-bags/research.md` § "Gate results". It is the reference for row B14 of `specs/006-separate-specialty-bags/quickstart.md` §4. If unanswered: T016 takes it by installing 0.2.2 again

**Checkpoint**: research.md § "Gate results" lists the kinds and family bits this client reports, or says which gates are unanswered.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure kind table and the `bagKind` of every specialty-bag slot, which the blocks
and the legend entries are labelled from.

**CRITICAL**: The legend work of US3 needs T005; the inventory field of T006 feeds the block `kind`
of US1 in game.

- [X] T005 Create `Logic/BagKinds.lua` (pure, no WoW API) per `specs/006-separate-specialty-bags/contracts/specialty-blocks.md` § `ns.BagKinds` and research R1, R2: `LIST` (the initial table of research R2 in its order, `REAGENT` and `GENERIC` not in it), `KindOf(family, reagentBag)` and `LabelKey(kind)`, with BagKind.kind, BagKind.bit and BagKind.labelKey as defined in `specs/006-separate-specialty-bags/data-model.md` § BagKind (bit test by arithmetic, no `bit` library, as `Sort.Accepts` in `Logic/Sort.lua`). Add the keys `BAG_KIND_REAGENT`, `BAG_KIND_GENERIC` and `BAG_KIND_<kind>` for every `LIST` row, with the enUS and ruRU texts of research R2, to `Locale/enUS.lua` and `Locale/ruRU.lua`. In `Bagger.toc` add `Logic/BagKinds.lua` after `Logic/Classifier.lua`. First create `tests/unit/bagkinds_spec.lua` with the `BagKinds` cases of `specs/006-separate-specialty-bags/quickstart.md` §1: `REAGENT` when `reagentBag` is true whatever the family; each `LIST` bit gives its kind; a mask with two known bits gives the first in table order; unknown bits, 0, nil, negative and non-number families give `GENERIC`; `LabelKey` for every kind, for nil and for an unknown value; every `LabelKey` result is assigned in both locale files (read `Locale/enUS.lua` and `Locale/ruRU.lua` as text with `io.open` and match `KEY =` in each, so no WoW global such as `GetLocale` is stubbed, per `.claude/rules/pure-logic-and-tests.md`; executing ruRU.lua would need a `GetLocale` stub, and `ns.L` falls back to the key, so a lookup would not catch a missing key); `LIST` entries have distinct positive bits and distinct kinds. Nothing calls the module yet
- [X] T006 In `Inventory.lua` `ScanBag` set BagSlot.bagKind (`specs/006-separate-specialty-bags/data-model.md` § BagSlot) on every scan per `specs/006-separate-specialty-bags/contracts/specialty-blocks.md` § `ns.Inventory`: `ns.BagKinds.KindOf(family, reagentBag)` for a specialty bag that is not the keyring, nil for ordinary bags and the keyring. `specialty`, `family`, `keyring`, `reagentBag`, `OrderedSlots()` and `FreeAndTotal()` do not change (FR-018, FR-010). First extend `tests/unit/inventory_spec.lua` (every `before_each` that loads `Inventory.lua`, four separate `ns` tables at about L6, L96, L250 and L514, now also loads `Logic/BagKinds.lua` into its `ns` through `tests/helpers/load.lua`): `bagKind` is set for a family bag (e.g. family 4 gives `SOUL`) and for the reagent bag (`REAGENT`, family 0), nil for an ordinary bag and for the keyring; when a bag is swapped (family changes between two scans, or the reagent bag is replaced by an ordinary bag) the next scan re-derives it; `FreeAndTotal` is unchanged for the same bags. Depends on T005

**Checkpoint**: `luacheck .` and `busted` pass; the game looks and behaves exactly as before (no section uses `bagKind` yet).

---

## Phase 3: User Story 1 - The reagent bag is its own section above the keyring (Priority: P1) MVP

**Goal**: All slots of the reagent bag form one block (items in slot order, then empty slots) on its
own row with the keyring's gap, after the ordinary bags' slots and before the keyring, identical in
both display modes; its items keep their category colours (FR-001 to FR-008, FR-012, FR-013,
FR-016, SC-001, SC-003, SC-005).

**Independent Test**: Carry a reagent bag with a few items and some empty slots, open the window
with "separate groups" off and on; the reagent bag's slots form a block below the ordinary bags'
slots and above the keyring, and none of them appear in the grid above (quickstart B2-B5, B10-B12).

### Implementation for User Story 1

- [X] T007 [US1] In `Logic/Layout.lua` change `Layout.Group` and add `Layout.BlockKinds` per `specs/006-separate-specialty-bags/contracts/specialty-blocks.md` § `ns.Layout` and research R3: a slot with `specialty == true` and `keyring ~= true`, unless pinned, goes only to the `SPECIALTY_BAG` section of its bag, with the section fields of `specs/006-separate-specialty-bags/data-model.md` § CategorySection (CategorySection.key `SPECIALTY_BAG`, CategorySection.bag, CategorySection.kind from BagSlot.bagKind or `GENERIC`, CategorySection.block, CategorySection.slots: occupied slots then empty slots, each in input order); one section per bag in the order of the bag's first slot in the input, after `EMPTY` and before `KEYRING`, omitted when it has no slots. Category sections and `EMPTY` then hold `specialty ~= true` slots only: remove the general-then-specialty split inside a category (003 FR-007d) and in `EMPTY` (001 FR-014). `PINNED` and `KEYRING` do not change. `BlockKinds(sections)` returns the `kind` of each visible `SPECIALTY_BAG` section with slots, in section order, `{}` when none. Update the header comments of `Layout.Group`. First, in `tests/unit/layout_spec.lua` (line numbers as on `main` at `4bada9b`; find the cases by name), rewrite the cases that research R8 says change meaning so that they expect `SPECIALTY_BAG` blocks, keeping their no-specialty variants unchanged (they must pass as-is, FR-013):
  - `describe("Group")` (~L262): "puts general-purpose empty slots first, then specialty, each in bag order" (~L275) and "keeps a specialty-only EMPTY section visible" (~L307).
  - `describe("Group by category")`: "keeps EMPTY when only specialty slots are empty" (~L388) and "lists general-purpose empty slots before specialty ones, mixed with items" (~L411).
  - 001 `describe("keyring slots")` (~L667-L784): delete the whole describe. It is superseded by `describe("Group keyring section (002)")`, and its fixtures (bag -1 with `specialty = true` and no `keyring` flag) are records that cannot occur; under the new rule its cases at ~L705, ~L715, ~L725, ~L733, ~L741, ~L752 (errors), ~L759 and ~L771 break.
  - 002 `describe("Group keyring section (002)")`, "keeps keyring slots out of EMPTY and the category sections" (~L850): expect `EMPTY` = `{ "0:2" }` plus a `SPECIALTY_BAG` block `{ "1:1" }`.
  - 002 `describe("no keyring slots: 001 regression (002)")`, "Group yields only the 001 sections, none a block, whether keyring is nil or false" (~L1075): make the bag 1 empty slot of `inventory()` `specialty = false`, so the case stays a true no-specialty regression (FR-013) with the same expected sections.
  - 003 `describe("Group: general-purpose slots before specialty slots (003)")` (~L1140): rewrite its specialty cases (~L1177, ~L1189, ~L1197, ~L1208, ~L1213, ~L1243) to the block rule or delete those the new block cases below replace; keep "with no specialty bag the result is plain bag order, as before (FR-007d)" (~L1232) and "keeps every slot exactly once" (~L1253) as they are.
  Then add the single-bag cases of quickstart §1 § `Layout.Group` and § `Layout.BlockKinds`: a reagent bag (`specialty = true`, `reagentBag = true`, `bagKind = "REAGENT"`) gives one block, items in slot order then empties, after `EMPTY` and before `KEYRING`; no slot of it in a category or `EMPTY`; every occupied slot appears exactly once; a pinned Hearthstone in a specialty bag is only in `PINNED` (FR-012); an empty-only bag gives a block of empties, a full bag a block of items; a bag whose only slots are pinned gives no block; a missing `bagKind` gives `kind = "GENERIC"`; a pending occupied slot without a `category` stays in its bag's block (it does not go to `MISC`); slots in a block keep their `category` field unchanged (FR-007); with no specialty slot the result equals the pre-feature result; with no keyring the block is the last section; `BlockKinds` gives the kinds in block order and `{}` without blocks. Independent of T005 and T006 (the specs build slot records directly)
- [X] T008 [US1] In `Logic/Layout.lua` let `Layout.ColumnsFor(totalSlots, separateGroups, blocks)` take a list of block sizes as well as a number (a number `b` means `{ b }`, nil or 0 means no block) and count, per block, `ceil(size / columns)` rows and one more group in the worst case (research R4, `specs/006-separate-specialty-bags/data-model.md` § Layout); `Layout.Compute` passes the list of visible block-section sizes when `opts.columns` is not given (contracts/specialty-blocks.md § `ns.Layout`). Results for nil, 0 and a single number stay those of 002. First add to `tests/unit/layout_spec.lua`: list form; `{}`, `{ b }` and `b` give the same value; two blocks count two groups and per-block rounding (two blocks of 1 slot need 2 rows, not 1), so the result is never smaller than the one-number form of their sum; the existing `ColumnsFor` and `Compute` cases pass unchanged; `Compute` with a reagent block and a keyring block places each on its own row with `groupGap` above it, with the same positions relative to each block in both modes, and, for every input where `ColumnsFor` returns fewer than 25 columns, `Compute` with a reagent block plus a keyring block gives `height <= maxHeight` and `scale == 1`, in both display modes. Depends on T007

**Checkpoint**: US1 is complete: the reagent bag and the keyring are two blocks in the window, sized correctly; quickstart B2-B5 and B10-B12 can be tried in game. The legend has no entry for the block yet (US3).

---

## Phase 4: User Story 2 - Every other specialty bag gets its own section too (Priority: P2)

**Goal**: One block per specialty bag of any kind, in bag order, each on its own row, never
splitting the ordinary grid, rebuilt when a bag is equipped, removed or swapped (FR-001, FR-005,
FR-006, FR-014, SC-001).

**Independent Test**: Equip a quiver or a soul bag (in a middle bag slot if possible) besides the
reagent bag, put matching items in it and open the window: two blocks in bag order, the reagent
block last above the keyring (quickstart B9, B16).

### Implementation for User Story 2

- [X] T009 [US2] Cover several specialty bags (research R3, R6; no new production code expected). In `tests/unit/layout_spec.lua` add: two and three specialty bags of different kinds give one block each, in bag order, after `EMPTY` and before `KEYRING`; a specialty bag in a middle bag slot (e.g. bag 2 of 0-4) does not split the ordinary sections and its block still comes after `EMPTY`; two bags of the same kind give two blocks with the same `kind` and `BlockKinds` lists that kind twice; no slot of one bag appears in another bag's block; `Compute` with three blocks (two specialty bags and the keyring) starts each on its own row with `groupGap` in both display modes. In `tests/unit/inventory_spec.lua` add: equipping, removing and swapping a specialty bag between two scans makes `OrderedSlots` carry the new bags' records with their `bagKind` and drops the removed bag's records. If a case fails, fix it in `Logic/Layout.lua` or `Inventory.lua` in this task, within contracts/specialty-blocks.md. Depends on T006, T008

**Checkpoint**: US1 and US2 are complete: every specialty bag is its own block; quickstart B16 can be tried in game (legend entries still missing).

---

## Phase 5: User Story 3 - Blocks are named in the legend and the window's numbers stay honest (Priority: P3)

**Goal**: One text-only legend entry per block, in block order, before "Keyring", naming the bag's
kind in the client language ("Specialty bag" for an unknown kind), following every re-layout; the
footer, dimming, item handling and sort unchanged (FR-009, FR-009a, FR-009b, FR-010, FR-011,
FR-014, FR-015, SC-004, SC-006).

**Independent Test**: Open the window with a reagent bag and a keyring, open the legend and read the
entries; check the footer; press Sort and compare with the result before the feature (quickstart
B6-B8, B13-B15, B17-B19).

### Implementation for User Story 3

- [X] T010 [US3] In `UI/Legend.lua` implement `Legend.Rows(categories, hasKeyring, bagKinds)` and `Legend:SetBagKinds(kinds)` per `specs/006-separate-specialty-bags/contracts/specialty-blocks.md` § `ns.Legend` and research R5, with the bag-kind row of `specs/006-separate-specialty-bags/data-model.md` § Legend row (`key = "SPECIALTY_BAG"`, `labelKey` from `ns.BagKinds.LabelKey`, no `color`): one row per kind in list order, after the category rows and before the `KEYRING` row; nil or `{}` gives the 002 rows. `SetBagKinds` copies the list; when the panel exists it shows one pooled text-only font string per kind after the specialty-slot swatch row (created on first need, reused, hidden when unused, never more than the number of kinds ever shown, so bounded by `ns.Compat.MaxBag()`), moves the keyring row below them and resizes the panel; `build` and `Toggle` use the stored list, and `refreshKeyring` counts the shown bag-kind rows in the panel height. The legend frame stays plain and non-secure; text changes only. The existing "specialty slot (not counted)" swatch row stays. First extend `tests/unit/legend_spec.lua` (its `ns` now also loads `Logic/BagKinds.lua`): one text-only row per kind, in order, before `KEYRING`; two equal kinds give two equal rows; an unknown kind gives `BAG_KIND_GENERIC`; nil and `{}` give exactly the 002 rows with and without a keyring; `SetBagKinds` before the panel exists does not error and does not create frames; the caller's list is copied. Depends on T005
- [X] T011 [US3] In `UI/Frame.lua` `layoutAll`, after placing the buttons, call `ns.Legend:SetBagKinds(ns.Layout.BlockKinds(sections))`, nil-safe when `ns.Legend` or `SetBagKinds` is missing (contracts/specialty-blocks.md § `ns.UI`, research R5). Nothing else changes: `UI:Refresh` still defers `layoutAll` in combat, so the legend entries change together with the blocks (FR-014). `luacheck .` and `busted` stay green (no spec covers `UI/Frame.lua`; checked in game by B6, B9, B17). Depends on T007, T010
- [X] T012 [US3] Finalise the kind table from the gates (FR-009b, research R2 "trim/extend"). From `specs/006-separate-specialty-bags/research.md` § "Gate results" (T001-T003): in `Logic/BagKinds.lua` keep in `LIST` exactly the kinds the client confirmed in G2, with the family bits confirmed in G1/G3 (a kind seen in G2 without a sample in G3 keeps or gets a row only when G1 showed its bit with such a bag carried, per quickstart §3); add a row for any kind the client added, with names the user accepts. In `Locale/enUS.lua` and `Locale/ruRU.lua` remove the `BAG_KIND_*` keys of dropped rows and add those of new rows, every kept kind named in both files. Update `tests/unit/bagkinds_spec.lua` to the final table first. Record the final table, with each row's gate, in research.md R2 and the kind list in `specs/006-separate-specialty-bags/data-model.md` BagKind.kind; note there any kind left as "Specialty bag" and why. If the gates are still unanswered when T011 is done, leave this task open and report it: FR-009b keeps the feature from being marked done until the user has confirmed the kinds. Depends on T001, T002, T003, T005, T010

**Checkpoint**: All stories are implemented; the legend names each block.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T013 [P] Update `README.md` to the new window: each specialty bag (reagent bag, quiver, soul bag, profession bag …) is its own block after the ordinary bags' slots and before the keyring, items in bag order then its empty slots, the same in both display modes; the legend (`?`) names each block by its bag's kind as a text-only line; in § Sorting replace the sentence that a category shows the items in general-purpose bags first and those in specialty bags after them (it no longer applies, spec Assumptions). Describe the specialty-bag kinds in general words (reagent bag, quiver, soul bag, profession bag …), not as the list of `ns.BagKinds.LIST`, so it does not wait for the gates. Depends on T011
- [X] T014 [P] Add an entry to `CHANGELOG.md` under `[Unreleased]` (no version bump, as in features 002-005): Changed, every specialty bag (the reagent bag, quiver, soul, herb and other profession bags) is shown as its own block above the keyring, items in bag order then empty slots, identical with "separate groups" on or off, with one text-only legend entry per block naming the bag's kind; category groups and the empty-slot area now hold the ordinary bags' slots only. Footer, dimming, sort and settings unchanged. Name the kinds in general words, not the unconfirmed table, so it does not wait for the gates. Depends on T011
- [X] T015 Final offline checks of `specs/006-separate-specialty-bags/quickstart.md` §1: `luacheck .` reports 0 warnings and 0 errors; `busted` passes, including `tests/unit/sort_spec.lua` and `tests/unit/sorter_spec.lua` without any change on this branch (FR-015, SC-006); `git diff main...HEAD -- Compat.lua Logic/Sort.lua Sorter.lua UI/ItemButtons.lua Logic/DB.lua Core.lua .luacheckrc tests/unit/sort_spec.lua tests/unit/sorter_spec.lua` is empty (plan.md § Source Code "Unchanged", research R7); `Inventory:FreeAndTotal` is unchanged; no new event, hook, `OnUpdate`, global, setting, button or SavedVariables field; no new game API name outside `Compat.lua`; every `BAG_KIND_*` key is in both locale files. Fix what fails in the file concerned. Run it again after T012 lands if T012 is done later. Depends on T009, T011
- [X] T016 In-game verification (needs the user): ask the user to install the build and run B1-B19 of `specs/006-separate-specialty-bags/quickstart.md` §4 on the WoW Forever client (ruRU; B19 on enUS if possible; B14 against the record of T004), and write each result with the date to `specs/006-separate-specialty-bags/research.md` under a new section "Checklist results"; rows marked "other specialty bag" that cannot be run are recorded as skipped with the reason. A failed row gets its own fix task before this one is closed. Depends on T004, T012, T013, T014, T015
- [X] T017 [US2] Fix (B9, FR-014): after the reagent bag is unequipped with the window open, its block stays although the client reports 0 slots for bag 5. In `Inventory.lua` `Inventory.Flush` also rescans every tracked bag whose size differs from the number of scanned records, so it does not depend on `BAG_UPDATE` naming that bag. Test first in `tests/unit/inventory_spec.lua`. Depends on T006

---

## Dependencies & Execution Order

### Phase Dependencies

- **Gates (Phase 1)**: T001-T004 can be run by the user at any time (records written in numeric order), best in one session and
  before any new build is installed (T004 needs 0.2.2). Only T012 needs G1-G3; only T016 needs T004.
- **Foundational (Phase 2)**: T005 -> T006.
- **US1 (Phase 3)**: T007 -> T008. T007 does not need Phase 2 (its specs build slot records
  directly), but runs after it in task order.
- **US2 (Phase 4)**: T009 after T006 and T008.
- **US3 (Phase 5)**: T010 after T005; T011 after T007 and T010; T012 after T010 and T001-T003.
- **Polish (Phase 6)**: T013 and T014 after T011; T015 after T009 and T011, repeated after T012; T016 last (it also needs T012 for B6/B17 and FR-009b).

### User Story Dependencies

- **US1 (P1)**: needs nothing but the layout (T007, T008); in game its block is labelled from T006.
- **US2 (P2)**: no new code beyond US1 and the family bits of T005; T009 adds its test coverage.
- **US3 (P3)**: the legend needs T005 (labels) and T007 (`BlockKinds`); the final labels need the gates.

### Files edited by more than one task (one task at a time)

- `Logic/Layout.lua`, `tests/unit/layout_spec.lua`: T007, T008, T009
- `Inventory.lua`, `tests/unit/inventory_spec.lua`: T006, T009
- `Logic/BagKinds.lua`, `tests/unit/bagkinds_spec.lua`, `Locale/enUS.lua`, `Locale/ruRU.lua`: T005, T012
- `specs/006-separate-specialty-bags/research.md`: T001-T004, T012, T016

### Parallel Opportunities

- T001-T004 (user, in game) alongside any code task; not marked [P] because they all write to `research.md`.
- T007 [US1] can run in parallel with T005/T006 (different files, no dependency).
- T010 [US3] can run in parallel with T007/T008 once T005 is done (`UI/Legend.lua` vs `Logic/Layout.lua`).
- T013 and T014 in parallel.

Because each task is its own branch and PR merged in order, the recommended execution is the
numeric order; the parallel pairs above only say which tasks do not touch each other's files.

---

## Parallel Example: after T005

```text
Task: "T007 [US1] Layout.Group SPECIALTY_BAG blocks + BlockKinds in Logic/Layout.lua (+ layout_spec)"
Task: "T010 [US3] Legend.Rows bag-kind rows + SetBagKinds in UI/Legend.lua (+ legend_spec)"
Task (user): "T001-T003 gates G1-G3 in game"
```

---

## Implementation Strategy

### MVP First (User Story 1)

1. Ask the user for T001-T004 early (they do not block code).
2. T005, T006 (kind table, `bagKind`).
3. T007, T008: the reagent bag is its own block above the keyring, sized correctly.
4. **Stop and validate**: quickstart B2-B5, B10-B12 in game if the user wants an early look.

### Incremental Delivery

1. US1 (T007-T008) -> the player's request is met.
2. US2 (T009) -> verified for every specialty bag, in bag order.
3. US3 (T010-T012) -> legend entries, final kind table after the gates.
4. Polish (T013-T016) -> docs, changelog, offline checks, in-game checklist.

---

## Notes

- Each task leaves `luacheck .` and `busted` green; the spec change and the code change it covers
  are in the same task.
- No release in this feature: the `CHANGELOG.md` entry goes under `[Unreleased]` and
  `## Version:` in `Bagger.toc` is not bumped (convention of features 002-005; plan.md
  "Implementation notes").
- Tick tasks in this file and move their tickets on the Bagger board as they land (CLAUDE.md).
