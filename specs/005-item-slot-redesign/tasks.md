---

description: "Task list for 005-item-slot-redesign"
---

# Tasks: Item Slot Redesign

**Input**: Design documents from `/specs/005-item-slot-redesign/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R11), data-model.md, contracts/item-slots.md, quickstart.md (gates G1-G5, checklist V1-V19)

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. For the new module and
the `Compat` additions the specs are tasks of their own, written first and failing first. Where an
existing file changes (`UI/ItemButtons.lua`, `Inventory.lua`, `Core.lua`), its spec changes in the
same task, test first, so that `busted` is green at the end of the task.

**Organization**: Grouped by user story, in priority order (US1 and US3 are P1, US2 is P2). Paths
are relative to the repository root (the addon folder). No setup phase: the project, tooling and
test harness exist from feature 001. Run `luacheck .` and `busted` after every Lua change
(CLAUDE.md).

**Gates do not block**: T001-T006 are run by the user in game. Only T015, T016 and T021 use gate
results, and each says what it does without them. Until then the slots have the background
`bags-item-slot64`, the plain border and the plain quality mark.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task of the same phase)
- **[Story]**: US1, US2 or US3 (spec.md)

---

## Phase 1: Client Art Gates (in game, needs the user)

**Purpose**: Find out which slot art this client has and uses, and record how the slots look today.
Each gate chooses between client art and a plain version, or supplies a number; a "no" is a result,
not a stop. The addon does not have to be changed for any of them.

- [X] T001 Gate G1 (needs the user): ask the user to run G1a and G1b of `specs/005-item-slot-redesign/quickstart.md` §3 in game and paste the five and the three printed lines; record them with the date in `specs/005-item-slot-redesign/research.md` § "Gate results" with what they decide: which atlases and which files exist (only those may be listed in T015 and T021), and which call tells a missing file from a present one (`GetFileIDFromPath`, `GetTexture()` or neither, for `Compat.HasArt` in T015). If unanswered: no file is listed and `HasArt` stays as T011 leaves it
- [X] T002 Gate G2 (needs the user): ask the user to run G2a of `specs/005-item-slot-redesign/quickstart.md` §3, then G2b with Bagger switched off on the four slots named there (empty, common item, uncommon item, equipped item), and to send the lines and a screenshot of the client's bag; record in `specs/005-item-slot-redesign/research.md` § "Gate results" whether the template has `IconBorder` or other art as fields (for T021), and which background, border and quality art, with its size, the client's own slots use (first candidates for T015 and T021). If the client marks common items too, report that to the user; FR-007 still holds and nothing is built for it (research R6). If unanswered: the candidates keep the order of research R3 to R5 and only `IconBorder` is suppressed
- [X] T003 Gate G3 (needs the user): ask the user to run the two helper lines, G3a and G3b of `specs/005-item-slot-redesign/quickstart.md` §3 (with the art and size from T002 if G2b named others) and to send a screenshot of each; record in `specs/005-item-slot-redesign/research.md` § "Gate results" whether the border is drawn into the background art, else whether the separate border looks like the client's, its size and offset, and whether it touches the neighbouring slot (numbers for T015). If the client's border has to overlap the icon to look right, report it to the user: that is a spec change (research R4). If unanswered: the border stays plain. Best after T002
- [X] T004 Gate G4 (needs the user): ask the user to run G4a, G4b (after a `/reload`, the helper lines and G3a) and G4c of `specs/005-item-slot-redesign/quickstart.md` §3 and to send a screenshot of G4a and G4b and the nine lines of G4c; record in `specs/005-item-slot-redesign/research.md` § "Gate results" which style looks like the client's own mark in the T002 screenshot, its size, and which colour table matches the colour G2b printed (for T021). If unanswered: the quality mark stays plain and the colour tables keep the order of research R6. Best after T002 and T003, whose screenshot and test slots it uses
- [X] T005 Gate G5 (needs the user): ask the user to run G5 of `specs/005-item-slot-redesign/quickstart.md` §3 with Bagger on, pointing at a Bagger slot, and to paste the two lines; record in `specs/005-item-slot-redesign/research.md` § "Gate results" whether the hover and pressed art have the size of the slot (37) (for T016). If unanswered: the highlights stay untouched
- [X] T006 Record the slots before the update (needs the user): ask the user, while the released version 0.2.1 is still installed, to take a screenshot of the open bag window and to run `/bagger debug` after opening the bags with a full inventory; note the date and the `last full refresh` time in `specs/005-item-slot-redesign/research.md` § "Gate results". It is the reference for V10 and V15 of `specs/005-item-slot-redesign/quickstart.md` §4. If unanswered: T026 takes it by installing 0.2.1 again

**Checkpoint**: research.md § "Gate results" names, per piece, the client art with its numbers or `plain`.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure look module and the client shim that the slots are drawn from.

**CRITICAL**: No user story work can begin until this phase is complete.

- [X] T007 [P] In `.luacheckrc` add the new `read_globals` `GetFileIDFromPath`, `ITEM_QUALITY_COLORS` and `BAG_ITEM_QUALITY_COLORS` (plan.md § Source Code)
- [X] T008 [P] Create `tests/unit/slotlook_spec.lua` (must fail first) with the `SlotLook` cases of `specs/005-item-slot-redesign/quickstart.md` §1: `Choose` takes the first existing candidate per piece, gives `plain` when none exists, lets each piece fall back alone, gives `shared` only with a chosen `bordered` background, and calls `exists` at most once per record; `Drop` changes only the failed piece and chooses a shared border again when its background is dropped; `Describe` gives the three forms of `specs/005-item-slot-redesign/contracts/item-slots.md`; every record of `SlotLook.CANDIDATES` meets the validation rules of `specs/005-item-slot-redesign/data-model.md` § Art record (`reach` against `Layout.DEFAULTS.gap` of `Logic/Layout.lua`); `QualityColor` is nil for nil, text, 0, 1, an unknown quality, a malformed colour and nil or empty sources, gives a colour from 2 up, also above epic, takes the first source that has it, and uses the second when the first lacks the quality. `Choose` and `Drop` are tested with candidate lists the spec sets itself and restores, so T015 and T021 do not break them
- [X] T009 Create `Logic/SlotLook.lua` (pure, no WoW API) per `specs/005-item-slot-redesign/contracts/item-slots.md` § `ns.SlotLook` and research R1 and R6: `CANDIDATES`, `PLAIN`, `SHARED`, `MIN_QUALITY`, `Choose`, `Drop`, `QualityColor`, `Describe`. Field rules are those of `specs/005-item-slot-redesign/data-model.md`: ArtRecord.kind, ArtRecord.name, ArtRecord.outset, ArtRecord.x, ArtRecord.y, ArtRecord.reach and ArtRecord.bordered (§ Art record); SlotLook.background, SlotLook.border and SlotLook.quality (§ Slot look); the colour rules of § Quality colour. Task-specific starting values, until T015 and T021: the background list holds only the atlas `bags-item-slot64` without `bordered`, the border and quality lists are empty. Makes T008 pass. Depends on T008
- [X] T010 [P] Create `tests/unit/compat_slotart_spec.lua` (must fail first), in the style of `tests/unit/compat_skin_spec.lua`, with stubs for the game names: `HasArt` follows `HasAtlas` for an atlas; for a file it is true for a `GetFileIDFromPath` result above 0, false for nil and 0, true when the client lacks that function, and false when it raises an error; it is false for nil, a non-table and a record without a valid `kind` or `name`; `SetArt` sets the atlas or the file and returns true, returns false when the call raises an error or the record is malformed; `QualityColorSources` returns the existing tables in the order `BAG_ITEM_QUALITY_COLORS`, `ITEM_QUALITY_COLORS`, the same table objects and not copies, and an empty array when neither exists. None of the three ever errors
- [X] T011 In `Compat.lua` implement `HasArt(record)`, `SetArt(texture, record)` and `QualityColorSources()` per `specs/005-item-slot-redesign/contracts/item-slots.md` § `ns.Compat` and research R2 and R6, with ArtRecord.kind and ArtRecord.name as defined in `specs/005-item-slot-redesign/data-model.md` § Art record. The new game names appear in this file only. Makes T010 pass. Depends on T007, T010

**Checkpoint**: `luacheck .` and `busted` pass; the game behaves and looks exactly as before (nothing calls the new code yet, and `Logic/SlotLook.lua` is not in the `.toc`).

---

## Phase 3: User Story 1 - Slots look like the client's own item slots (Priority: P1) MVP

**Goal**: The client's slot background and slot border on every slot, each with its own plain
fallback, and never two frames (FR-001 to FR-005, FR-011, FR-012, SC-001).

**Independent Test**: Open the bag window beside a client window that shows item slots and compare
an empty and a filled slot in each (quickstart V1-V5).

### Implementation for User Story 1

- [X] T012 [US1] In `Bagger.toc` add `Logic/SlotLook.lua` after `Logic/Theme.lua` (plan.md § Source Code). Depends on T009
- [X] T013 [US1] In `UI/ItemButtons.lua` draw the slot background from the look (contracts/item-slots.md § `ns.ItemButtons`, research R1, R3): `ItemButtons.Look()` calls `SlotLook.Choose(ns.Compat.HasArt)` on the first call and keeps the result for the session; `backgroundOf` places the art on `BACKGROUND` by the record's ArtRecord.outset, ArtRecord.x and ArtRecord.y (`specs/005-item-slot-redesign/data-model.md` § Art record) through `ns.Compat.SetArt`, or draws the dark square of data-model § Plain versions. When `SetArt` returns false, `SlotLook.Drop` makes the background plain for the session, and a slot drawn earlier follows at its next `Update` (invariant "every slot uses the same look"). Remove `ART_CANDIDATES`, `tryCandidate`, `applyArt`, `ItemButtons.ArtCandidates` and `ItemButtons.emptySlotArt`. First change the background cases of `tests/unit/itembuttons_spec.lua` (its `ns` now needs `SlotLook` and the new `Compat` functions): one background per button, reused; art, plain and failing art; the look is chosen once for all buttons. Without gate results this is `bags-item-slot64`, as today. Depends on T011, T012
- [X] T014 [US1] In `UI/ItemButtons.lua` draw the slot border from the look (research R4, SlotLook.border in `specs/005-item-slot-redesign/data-model.md` § Slot look): art is one texture on `BORDER` placed as in T013; `shared` draws nothing; `plain` draws today's four 1-unit lines in today's colour, which are created in no other case, so a slot never shows two frames. Failing border art drops the border alone; failing `bordered` background art makes the border choose again. `DiagnosticLine` keeps the normal-texture part and says whether the `Bagger lines` are shown (research R10). First change the frame and diagnostic cases of `tests/unit/itembuttons_spec.lua`: one border per button, reused, the same on empty, filled, specialty and keyring slots; no lines with art or a shared border; lines in `plain`. Without gate results the border is `plain`, as today. Depends on T013
- [X] T015 [US1] Enter the results of G1, G2b and G3 from `specs/005-item-slot-redesign/research.md` § "Gate results" in the background and border lists of `Logic/SlotLook.lua`: the art of the client's own empty slot first, `bags-item-slot64` after it; ArtRecord.bordered on the background if G3 found the border drawn in, else a border record with ArtRecord.outset (half of image size minus 37), ArtRecord.x, ArtRecord.y and ArtRecord.reach from G3 (field rules: `specs/005-item-slot-redesign/data-model.md` § Art record); each file with its gate named in a comment. Only if G1b found that `GetFileIDFromPath` is missing but `GetTexture()` tells a missing file apart, make `HasArt` in `Compat.lua` use that (research R2), with its case in `tests/unit/compat_slotart_spec.lua` first. `tests/unit/slotlook_spec.lua` stays green with the real numbers. For a gate that is unanswered when the other code tasks are finished: change nothing for its piece (background `bags-item-slot64`, border `plain`, no file listed) and write that in research.md; a later answer is a new task. Depends on T001, T002, T003, T014
- [ ] T016 [US1] Enter the result of G5: only if `specs/005-item-slot-redesign/research.md` § "Gate results" says that the hover highlight is not the slot's size, anchor it to the slot once in `createButton` of `UI/ItemButtons.lua` with `SetAllPoints`, nil-safe, with a case in `tests/unit/itembuttons_spec.lua` first (research R8, FR-005). The pressed texture is not touched. If it has the slot's size, or G5 is unanswered when the other code tasks are finished: no code change, and write that in research.md. Depends on T005, T014
- [X] T017 [P] [US1] In `Core.lua` replace the `empty slot art:` line of `/bagger debug` by `slot background:`, `slot border:` and `slot quality:`, each from `SlotLook.Describe(ItemButtons.Look(), piece)` (contracts/item-slots.md § `/bagger debug`, research R10, FR-012), nil-safe so that the existing cases without `ns.ItemButtons` or `ns.SlotLook` pass unchanged; the three lines are there before the bags are first opened too. First add the cases to `tests/unit/core_spec.lua`: art, part of the background art, and plain. Depends on T013

**Checkpoint**: Background and border come from the look and `/bagger debug` names them; quickstart V1-V5 can be tried in game.

---

## Phase 4: User Story 3 - Nothing else about the slots changes (Priority: P1)

**Goal**: Same size, positions, order, brackets, count, cooldown, dimming, locked look and item
handling, in and out of combat (FR-013 to FR-017, SC-003, SC-004, SC-007).

**Independent Test**: The in-game checklists of features 001 to 004 pass unchanged on the restyled
window (quickstart V10-V13, V15, V18, V19).

### Implementation for User Story 3

- [X] T018 [US3] Guard what must not change. In `tests/unit/itembuttons_spec.lua` add a case for the layers of `specs/005-item-slot-redesign/data-model.md` § Layers with art and with plain pieces: icon at `ARTWORK` 7 and 2 units inside the slot, brackets at `OVERLAY` 5, dimming at 6, own count at 7, and no size, anchor, parent or visibility call on the button itself from `Update` or `Clear`. Then check the code of T012-T014 and T017 and fix what deviates in `UI/ItemButtons.lua` and `Core.lua`: `git diff main...HEAD -- Logic/Layout.lua Logic/Theme.lua Logic/DB.lua Logic/Categories.lua Locale UI/Skin.lua UI/Frame.lua UI/Legend.lua UI/Money.lua Sorter.lua` is empty; no new event, timer, `OnUpdate`, hook, global, locale key, setting or item call; no frame created, moved, shown or hidden in combat by the new code; nothing allocated per slot and refresh for the look (research R9, data-model.md § Invariants). T015 and T016 may still wait for their gates; T025 repeats the check with them. Depends on T014, T017

**Checkpoint**: US1 and US3 together are the first build fit for daily use; quality is shown as before the feature.

---

## Phase 5: User Story 2 - Item quality is shown the way the client shows it (Priority: P2)

**Goal**: The client's mark in the client's colour on every slot with an uncommon or better item,
none elsewhere, also when the item's data arrives late (FR-006 to FR-011, SC-002, SC-005, SC-006).

**Independent Test**: Carry one item of each quality from poor to epic and compare each slot with
the same item in a client window (quickstart V6-V9, V14).

### Implementation for User Story 2

- [X] T019 [US2] In `UI/ItemButtons.lua` replace `setQuality` by a quality mark of our own (research R5, R6; SlotLook.quality in `specs/005-item-slot-redesign/data-model.md` § Slot look; § Quality colour, § Plain versions): on `OVERLAY` sub-level 4, created the first time a slot needs it, then recoloured or hidden on every `Update` and hidden on `Clear`; art is one texture set through `ns.Compat.SetArt`, placed like the border and tinted with the vertex colour; `plain` is four 2-unit lines in the quality colour along the slot's edge; failing art drops the quality piece alone. The colour comes from `SlotLook.QualityColor` with `ns.Compat.QualityColorSources()` fetched once per session; `ITEM_QUALITY_COLORS` is no longer named in this file. `SuppressTemplateArt` also hides `IconBorder`. First the cases in `tests/unit/itembuttons_spec.lua`: shown and recoloured for uncommon and up, hidden for poor, common, unknown, empty and cleared slots, a reused button never keeps a colour, the mark lies below the brackets, a template `IconBorder` is hidden, failing art leaves background and border alone, and with all three pieces `plain` a slot has background, lines and the right colour (SC-006). Without gate results the mark is `plain`. Depends on T014
- [X] T020 [P] [US2] In `Inventory.lua` fix item data that arrives late (research R7, contracts/item-slots.md § `ns.Inventory`): `Inventory.OnItemInfo` re-reads every occupied slot of the item that is pending or whose `facts.quality` is nil, and passes all slots it re-read to the existing `callRefreshButtons`, in combat too; a re-layout is still requested only when a category changed and still waits for the end of combat. First extend `tests/unit/inventory_spec.lua`: a re-read slot whose category did not change is redrawn without a re-layout; a slot that is not pending but has no quality is re-read; slots of other items and slots that have their quality are not; in combat the redraw happens and the re-layout waits
- [ ] T021 [US2] Enter the results of G1, G2 and G4 from `specs/005-item-slot-redesign/research.md` § "Gate results": in `Logic/SlotLook.lua` the quality list, the art that looks like the client's mark first, with ArtRecord.outset, ArtRecord.x, ArtRecord.y and ArtRecord.reach (field rules: `specs/005-item-slot-redesign/data-model.md` § Art record) and the gate named in a comment for a file; in `Compat.lua` the order of `QualityColorSources`, only if G4c and G2b show that the other table matches the client's slots, with its case in `tests/unit/compat_slotart_spec.lua` first; in `UI/ItemButtons.lua` the art fields G2a found beyond `IconBorder`, added to the suppressed ones, with a case in `tests/unit/itembuttons_spec.lua` first. For a gate that is unanswered when the other code tasks are finished: change nothing for its part (mark `plain`, order of research R6, only `IconBorder` suppressed) and write that in research.md; a later answer is a new task. Depends on T001, T002, T004, T015, T019

**Checkpoint**: All stories are implemented.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T022 [P] Add the notes of research R11: in `specs/001-combined-bag-categories/contracts/ui-window.md` § Item button, that the slot frame and the quality border are amended by `specs/005-item-slot-redesign/contracts/item-slots.md`; in `specs/001-combined-bag-categories/quickstart.md` §3, that the `empty slot art:` line is replaced by three lines and that `slot frame:` now reports Bagger's lines. The numbered checklists of 001 to 004 are not edited (SC-004)
- [X] T023 [P] Update `README.md`: the "same Bagger-drawn frame" sentence (the client's slot background and border, the quality mark for uncommon and better items, a plain version for each piece whose art is missing), and under "Reporting a problem" the three slot lines of `/bagger debug` instead of the empty-slot art. Describe what is in use after T015 and T021. Depends on T015, T017, T021
- [X] T024 [P] Add an entry to `CHANGELOG.md` under `[Unreleased]`: Changed, the item slots restyled after the client's own (background, border, quality mark for uncommon and better items), each with a plain fallback, no change to size, order, category brackets or settings, and the three slot lines in `/bagger debug`; Fixed, the quality colour of an item whose data arrives late. Describe what is in use after T015 and T021. Depends on T015, T017, T020, T021
- [X] T025 Final offline checks of `specs/005-item-slot-redesign/quickstart.md` §1: `luacheck .` reports 0 warnings and 0 errors; `busted` passes; the game-name grep matches `./Compat.lua` only; the item-action greps of 001 and 003 quickstart §1 give the same results as before; the checks of T018 hold on the finished branch, now including `Inventory.lua`. Fix what fails in the file concerned. Depends on T015, T016, T018, T019, T020, T021
- [ ] T026 In-game verification (needs the user): ask the user to run V1-V19 of `specs/005-item-slot-redesign/quickstart.md` §4 (V10 and V15 against the record of T006), and write each result with the date to `specs/005-item-slot-redesign/research.md` under a new section "Checklist results"; a piece whose gate was unanswered is judged as its plain version, and V2 and SC-001 are then noted as not met for it. A failed row gets its own fix task before this one is closed. Depends on T006, T022, T023, T024, T025

---

## Dependencies & Execution Order

- **Gates**: T001 -> T002 -> T003 -> T004 -> T005 is the order of quickstart §3, best in one
  session; T006 before any new build is installed. Only T015, T016 and T021 need gate results;
  T026 needs T006.
- **Foundational**: T008 -> T009; T007 and T010 -> T011. The two chains are independent of each
  other and of the gates.
- **US1**: T012 after T009; T013 after T011+T012; T014 and T017 after T013; T015 after T014 and
  T001-T003; T016 after T014 and T005.
- **US3**: T018 after T014+T017; it does not wait for the gates.
- **US2**: T019 after T014; T020 at any time (no dependency); T021 after T015+T019 and T001, T002,
  T004.
- **Polish**: T022 at any time; T023 after T015+T017+T021; T024 after T015+T017+T020+T021; T025
  after all code; T026 last.
- Unanswered gates hold back only T015, T016 and T021. These are closed without a code change once
  the other code tasks are finished; T025 repeats the check of T018 with them.
- Files edited by more than one task, one task at a time: `Logic/SlotLook.lua` T009, T015, T021;
  `Compat.lua` T011, T015, T021; `UI/ItemButtons.lua` and `tests/unit/itembuttons_spec.lua` T013,
  T014, T016, T018, T019, T021; `tests/unit/compat_slotart_spec.lua` T010, T015, T021; `research.md`
  T001-T006, T015, T016, T021, T026.

### Parallel Opportunities

- **At the start**: T007, T008, T010, T020 and T022, while the user runs T001-T006.
- **US1**: T017 (`Core.lua`) beside T014, T015 or T016.
- **US3**: none; one task.
- **US2**: T020 (`Inventory.lua`) beside any other task except T024-T026.
- **Polish**: T022, T023 and T024 together.

## Requirement Coverage

| Spec | Tasks |
|------|-------|
| FR-001 | T001, T002, T009, T013, T015; V2 in T026 |
| FR-002, FR-003 | T002, T003, T008, T009, T014, T015; V2, V3 in T026 |
| FR-004 | T013, T014; V4 in T026 |
| FR-005 | T005, T016; V5 in T026 |
| FR-006, FR-007 | T002, T004, T008-T011, T019, T021; V6 in T026 |
| FR-008 | T002 (G2a), T019, T021; V6 in T026 |
| FR-009 | T019, T020; V7, V8, V14 in T026 |
| FR-010 | T018, T019; V9, V11 in T026 |
| FR-011 | T008-T011, T013, T014, T019; V16, V17 in T026 |
| FR-012 | T008, T009, T017; V1 in T026 |
| FR-013 to FR-015 | T018, T025; V9-V11 in T026 |
| FR-016 | T018, T025; V12, V13 in T026 |
| FR-017 | T008 (numeric quality), T018; V18 in T026 |
| SC-001 | T015; V2 in T026 |
| SC-002 | T008, T019, T021; V6 in T026 |
| SC-003 | T006, T018; V10 in T026 |
| SC-004 | T018, T025; V19 in T026 |
| SC-005 | T019, T020; V8 in T026 |
| SC-006 | T019; V16 in T026 |
| SC-007 | T006, T018; V15 in T026 |

Edge cases: missing art T008-T011, T013, T014, T019; art that does not fit T003, T008, T015, T021;
quality not known yet T020; above epic T008, T009; similar colours T019, V9; reused slots T019;
full inventory V15; combat T018, T020, V12; both languages T018, V18.

## Implementation Strategy

- **Gates early, not first at any price**: ask for T001-T006 in one game session at the start and
  work on Phase 2 meanwhile. Without results the slots look as today, plus a plain quality line.
- **MVP = Phases 2 and 3** (T007-T017): background and border from the look. Ship it only together
  with Phase 4, which confirms that nothing else changed.
- Then US2 (quality) and the polish phase, each ending in a checkpoint.
- Per CLAUDE.md, one ticket and one branch per task (`005-TXXX-short-description`), a PR per task
  with auto-merge. As in 004, the base is the feature branch `005-item-slot-redesign`; this file has
  to be committed and pushed there before the first task branch is created from its ticket. T008 and
  T010 fail on purpose until T009 and T011: merge each pair in order.
