---

description: "Task list for 004-inventory-frame-redesign"
---

# Tasks: Inventory Frame Redesign

**Input**: Design documents from `/specs/004-inventory-frame-redesign/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R14), data-model.md, contracts/ui-skin.md, quickstart.md (gates G1-G4, checklist V1-V26)

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. Tests are written before
the code they cover and must fail first. The `Compat` additions are unit-tested with stubs.
`UI/Skin.lua`, `UI/Frame.lua`, `UI/Legend.lua` (frame part) and `UI/Money.lua` have no unit tests:
they are covered by the in-game checklist.

**Organization**: Grouped by user story, in priority order (US1 and US4 are P1, US2 is P2, US3 is
P3). Paths are relative to the repository root (the addon folder). No setup phase: the project,
tooling and test harness exist from feature 001. Run `luacheck .` and `busted` after every Lua
change (CLAUDE.md).

**Gates do not block**: T001-T004 are run by the user in game. Every other task except T017 can be
done while they are open: until T017 enters the gate results, `Theme.METAL_ATLASES` is empty and
the addon draws the `plain` tier.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task of the same phase)
- **[Story]**: US1, US2, US3 or US4 (spec.md)

---

## Phase 1: Client Art Gates (in game, needs the user)

**Purpose**: Find out which of the game's frame art this client has, and measure it. Each gate
chooses between the `metal` and the `plain` tier (or between a piece of art and its fallback); a
failed gate is a result, not a stop. Nothing here needs the addon to be changed.

- [X] T001 Gate G1 (needs the user): ask the user to type the G1a line of `specs/004-inventory-frame-redesign/quickstart.md` §3 in game, then G1b (skip if G1a printed `nil` for the portrait layout) and G1c (only if G1b printed no atlas names), and paste the output; record it with the date in `specs/004-inventory-frame-redesign/research.md` § "Gate results" with the decision it leads to: the frame helper, both layouts and their atlas names exist (metal tier possible; list the atlas names for T017), or not (tier `plain` everywhere, T017 enters nothing)
- [X] T002 Gate G2 (needs the user): ask the user to run G2a, G2b and G2c (in combat, at a training dummy) of `specs/004-inventory-frame-redesign/quickstart.md` §3 with the map and quest log window open, and to send the screenshot, the four printed lines and any error or "action blocked" text; record in `specs/004-inventory-frame-redesign/research.md` § "Gate results" whether the test frame looks like the reference, the insets and overhang worked out from the four lines (for T017), and the combat result. If it does not look like the reference or causes an error in combat: tier `plain`. Skip if G1 found no helper or no portrait layout. Depends on T001
- [X] T003 Gate G3 (needs the user): ask the user to run G3a and G3b of `specs/004-inventory-frame-redesign/quickstart.md` §3 in the same session as G2a (G3b draws on its test frame `BST`; if T002 was skipped, run G2a anyway: the frame is created before the line errors) and send the output and a screenshot; record in `specs/004-inventory-frame-redesign/research.md` § "Gate results" which round-crop function exists, whether the bag icon shows, whether it is round and whether it sits in the ring (size and offset for T017). If neither function exists: the square icon is used (research R4). Depends on T002
- [X] T004 Gate G4 (needs the user): ask the user to do G4a of `specs/004-inventory-frame-redesign/quickstart.md` §3 (compare Bagger's close button with the reference's, with a screenshot) and, only if they differ, to run G4b; record in `specs/004-inventory-frame-redesign/research.md` § "Gate results" whether the template's look is kept or which atlases T017 puts on the close button (research R5); if those are missing too, the template's look is kept (FR-019). Can be run before or after T001-T003

**Checkpoint**: research.md § "Gate results" names the tier for this client and, for `metal`, the atlas names, insets, overhang and icon position.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure theme module and the client shim every restyled part is built from.

**CRITICAL**: No user story work can begin until this phase is complete.

- [X] T005 [P] In `.luacheckrc` add the new `read_globals` `NineSliceUtil`, `NineSliceLayouts` and `SetPortraitToTexture` (plan.md § Source Code)
- [X] T006 [P] Create `tests/unit/theme_spec.lua` (must fail first) with the constants and decisions of `specs/004-inventory-frame-redesign/quickstart.md` §1: `Theme.PickTier` is `"metal"` only with all three capabilities `true`, `"plain"` for each one false, for nil and for a non-table; every entry of `Theme.COLORS` has four numbers in 0..1 and the body is see-through; every category colour of `ns.Categories` keeps a contrast ratio (relative luminance) of at least 3.0 against the opaque body colour (the old body colour gives 3.1 for Junk, the darkest; FR-013, SC-006); both tiers have every metric of `specs/004-inventory-frame-redesign/data-model.md` § Metrics; `Theme.FONTS` has non-empty candidate lists for `title`, `readout` and `inactive`; `Theme.METAL_ATLASES` is a list of strings and may be empty; `Theme.PickFont` returns the first existing candidate and nil when none exists
- [X] T007 Create `Logic/Theme.lua` (pure, no WoW API) per `specs/004-inventory-frame-redesign/contracts/ui-skin.md` § `ns.Theme` with the constants, `PickTier` and `PickFont`. Field rules are those of `specs/004-inventory-frame-redesign/data-model.md`: Theme.COLORS.body, Theme.COLORS.titleBar, Theme.COLORS.border, Theme.COLORS.rim, Theme.COLORS.rimOn, Theme.COLORS.boxFill, Theme.COLORS.boxRim, Theme.FONTS.title, Theme.FONTS.readout, Theme.FONTS.inactive (candidates from research R8), Theme.ICON, Theme.WINDOW_LAYOUT, Theme.PANEL_LAYOUT (candidate names from research R1), Theme.METAL_ATLASES and Theme.METRICS; Tier; Capabilities.windowLayout, Capabilities.panelLayout, Capabilities.atlases; and Metrics.inset, Metrics.overhang, Metrics.titleHeight, Metrics.footerHeight, Metrics.buttonSize, Metrics.buttonGap, Metrics.close, Metrics.medallion, Metrics.margin. Task-specific: `METAL_ATLASES` stays empty and `METRICS.metal` holds the `plain` numbers as placeholders until T017 (research R3). Makes T006 pass. Depends on T006
- [X] T008 In `tests/unit/theme_spec.lua` add the geometry cases (must fail first) of `specs/004-inventory-frame-redesign/quickstart.md` §1 for both tiers: `Theme.WindowSize` is the grid size plus the insets, `minWidth` applies to the grid width, an unknown tier behaves as `plain`; `Theme.GridOrigin` is the top-left inset; `Theme.ClampInsets` covers the overhang and the part of the corner icon outside the window, in the sign convention of `SetClampRectInsets`; `Theme.TitleWidth` is positive at window width 320 (`UI.MIN_WIDTH`) and at the largest grid (SC-003); footer fit: the counter box for `999/999` plus a six-figure money amount plus margins fits 320 minus the side insets. No document gives pixel widths for those two texts (001 only estimated the 320): put the estimates in named constants at the top of the case, with a comment that V17 confirms them in game. Depends on T007 (same file as T006)
- [X] T009 In `Logic/Theme.lua` implement `WindowSize`, `GridOrigin`, `ClampInsets` and `TitleWidth` per `specs/004-inventory-frame-redesign/contracts/ui-skin.md` § `ns.Theme` and the formulas of `specs/004-inventory-frame-redesign/data-model.md` § Metrics "Derived". `Logic/Layout.lua` is not touched. Makes T008 pass. Depends on T008
- [X] T010 [P] Create `tests/unit/compat_skin_spec.lua` (must fail first), in the style of `tests/unit/compat_pickup_spec.lua`, with stubs for the game names: `HasNineSlice` is false without `NineSliceUtil`, without `ApplyLayoutByName` and for an unknown layout, true through `NineSliceUtil.GetLayout` and, without that function, through `NineSliceLayouts[name]`; `ApplyNineSlice` passes the frame and the layout name on and returns true, returns false when the helper is missing or raises an error; `SetPortrait` returns `"portrait"` with `SetPortraitToTexture`, else `"mask"` when the texture's parent can create a mask texture, else `"square"` with the path set as a plain texture; none of the three ever errors. Names are resolved at call time
- [X] T011 In `Compat.lua` implement `HasNineSlice(layoutName)`, `ApplyNineSlice(frame, layoutName)` and `SetPortrait(texture, path)` per `specs/004-inventory-frame-redesign/contracts/ui-skin.md` § `ns.Compat` and research R2 and R4. `NineSliceUtil`, `NineSliceLayouts`, `SetPortraitToTexture` and `CreateMaskTexture` appear in this file only. Makes T010 pass. Depends on T005, T010

**Checkpoint**: `luacheck .` and `busted` pass; the game behaves and looks exactly as before (nothing calls the new code yet, and `Logic/Theme.lua` is not in the `.toc`).

---

## Phase 3: User Story 1 - The bag window looks like the game's own windows (Priority: P1) MVP

**Goal**: Border, title bar, round bag icon, close button and near-black body around an unchanged
item grid (FR-001 to FR-005, FR-016, FR-019, SC-001, SC-003).

**Independent Test**: Open the bag window next to the game's map and quest log window and compare
border, title bar, corner icon, close button and body by eye (quickstart V2-V5, V15, V16).

### Implementation for User Story 1

- [X] T012 [US1] Create `UI/Skin.lua` with `Skin.Tier`, `Skin.Font` and `Skin.ApplyWindow` per `specs/004-inventory-frame-redesign/contracts/ui-skin.md` § `ns.Skin` and research R1, R2, R4: `Tier` builds the capabilities from `ns.Compat.HasNineSlice` and `ns.Compat.HasAtlas` for each name in `Theme.METAL_ATLASES` (an empty list counts as false, so a failed G1 or G2 keeps the addon on `plain`) and decides once; `ApplyWindow` draws body, title strip and border, uses `Theme.WINDOW_LAYOUT` with a portrait and `Theme.PANEL_LAYOUT` without, drops to `plain` for this and every later build when `ns.Compat.ApplyNineSlice` returns false, adds the corner icon through `ns.Compat.SetPortrait` (with a 1 px gold rim in `plain`), and returns the same `chrome` on a second call. All frames unnamed, non-secure, mouse-disabled, without scripts; the border sits below the item buttons and the icon above the border (data-model.md § Frames). No game frame-helper name in this file. Depends on T009, T011
- [X] T013 [US1] In `Bagger.toc` add `Logic/Theme.lua` after `Logic/Layout.lua` and `UI/Skin.lua` before `UI/Frame.lua` (plan.md § Source Code). Depends on T012
- [X] T014 [US1] In `UI/Frame.lua` take the window geometry from the theme (contracts/ui-skin.md § `ns.UI`, research R3): `layoutAll` places each button at `Theme.GridOrigin(tier)` plus the position `ns.Layout.Compute` returns and sizes the window with `Theme.WindowSize(layout.width, layout.height, tier, UI.MIN_WIDTH)`; the content frame's anchors use the insets; `UI.TITLE_HEIGHT` and `UI.FOOTER_HEIGHT` are removed, `UI.MIN_WIDTH` stays. `Logic/Layout.lua`, the column rule and the scale rule are not touched (FR-012). Depends on T013
- [X] T015 [US1] In `UI/Frame.lua` `UI.BuildFrame` replace the flat background with `Skin.ApplyWindow(frame, { portrait = true })`; put the title in the title bar in `Skin.Font("title")`, drawn above the chrome, left-justified, one line, no word wrap, anchored left to the corner icon and right to the sort button once that exists (research R9); place the `UIPanelCloseButton` at `data-model.md` Metrics.close of the tier with its click behaviour unchanged (research R5); draw the free-slot text above the chrome. Name, strata, drag scripts, `UISpecialFrames` entry and saved anchor of `BaggerFrame` stay as they are. Depends on T014
- [X] T016 [US1] Add the `skin:` line to `/bagger debug` (research R13): first a case in `tests/unit/core_spec.lua` that expects `skin: metal` / `skin: plain` from a stubbed `ns.Skin.Tier`, then the line in `Core.lua` next to the "empty slot art" line, nil-safe so that the existing cases without `ns.Skin` pass unchanged. Depends on T013
- [X] T017 [US1] Enter the gate results of `specs/004-inventory-frame-redesign/research.md` § "Gate results": in `Logic/Theme.lua` fill Theme.METAL_ATLASES, Theme.WINDOW_LAYOUT and Theme.PANEL_LAYOUT from G1, and for the metal tier Metrics.inset, Metrics.overhang, Metrics.titleHeight, Metrics.footerHeight, Metrics.close from G2 and Metrics.medallion from G3 (field rules: `specs/004-inventory-frame-redesign/data-model.md` § Theme and § Metrics); only if G4 found that the close button differs, set its textures in `UI/Frame.lua` from the G4b atlases, guarded by `ns.Compat.HasAtlas`. If G1 or G2 selected `plain`, leave `METAL_ATLASES` empty and the placeholders in place, and note that in research.md. All of `tests/unit/theme_spec.lua` stays green with the real numbers. Depends on T001, T002, T003, T004, T015

**Checkpoint**: The window wears the new frame with the old title-bar buttons and footer text still in place; quickstart V1-V5 can be tried in game.

---

## Phase 4: User Story 4 - Nothing else changes (Priority: P1)

**Goal**: Same items, order, columns, colours, item handling, combat behaviour and saved position
(FR-012 to FR-018, FR-021, SC-002, SC-004, SC-007).

**Independent Test**: The in-game checklists of features 001 to 003 pass unchanged on the restyled
window (quickstart V12-V14, V18-V23, V26).

### Implementation for User Story 4

- [X] T018 [US4] In `UI/Frame.lua` `UI.BuildFrame` call `SetClampRectInsets` once with `Theme.ClampInsets(tier)`, only when the frame has that method, so that the corner icon and the close button stay on screen (FR-015, research R3); `SetClampedToScreen`, the drag scripts, `UI.SavePosition` and `UI.RestorePosition` stay unchanged. Depends on T015
- [X] T019 [US4] Check the window code of T012-T018 against the base branch and fix what deviates in `UI/Skin.lua` and `UI/Frame.lua`: `git diff main...HEAD -- Logic/Layout.lua Logic/DB.lua Logic/Categories.lua Locale UI/ItemButtons.lua Inventory.lua Sorter.lua` is empty; the only changed existing spec is `tests/unit/core_spec.lua`, by addition; no new event, timer, `OnUpdate`, hook, global, locale key or setting; no frame created, moved, shown or hidden in combat by the new code; no secure template on a new frame (research R11, R12, data-model.md § Invariants). Depends on T016, T018

**Checkpoint**: US1 and US4 together are the first build fit for daily use.

---

## Phase 5: User Story 2 - Buttons and readouts match the new frame (Priority: P2)

**Goal**: Three identical gold-rimmed buttons, the free-slot count in its own box, money inside the
border, text in the reference colours (FR-006 to FR-010).

**Independent Test**: Compare shape, rim, hover highlight and text colour of each control with the
reference, then use each one: it does what it did before (quickstart V6-V10, V17).

### Implementation for User Story 2

- [X] T020 [US2] In `UI/Skin.lua` add `Skin.MakeButton`, `Skin.SetFace`, `Skin.SetOn` and `Skin.MakeBox` per `specs/004-inventory-frame-redesign/contracts/ui-skin.md` § `ns.Skin` and research R6 and R7: the button is a square of `data-model.md` Metrics.buttonSize with dark fill, 1 px gold rim and the square highlight, no template; `SetFace` sets an icon as the button's normal texture inset by the rim (so the sort button can still desaturate it) or a letter in the title font; `SetOn` locks the highlight and switches the rim between `data-model.md` Theme.COLORS.rim and Theme.COLORS.rimOn; the box has a dark fill, a 1 px grey rim and a readout-font text, and its `SetText` also resizes it to the text. No `UIPanelButtonTemplate`. Depends on T012
- [X] T021 [US2] In `UI/Frame.lua` build the legend, groups and sort buttons with `Skin.MakeButton` and `Skin.SetFace` (sort: the atlas or broom icon chosen in 003; groups: `ns.L.GROUPS_BUTTON`; legend: `?`) and remove `makeTitleButton`; order right to left close, legend, groups, sort, with `data-model.md` Metrics.buttonGap between them; `UI.UpdateGroupsButton` and `UI.UpdateSortButton` use `Skin.SetOn`, and the sort button keeps its desaturated busy icon. Builder names, arguments, click scripts and tooltips stay as they are (contracts/ui-skin.md § `ns.UI`, FR-007). Depends on T015, T020
- [X] T022 [US2] In `UI/Frame.lua` replace the footer text with `Skin.MakeBox` at the bottom left inside the inset; `UI.UpdateFooter` sets the box's text from `ns.L.FREE_SLOTS` and does nothing else, so it stays safe in combat (contracts/ui-skin.md § `ns.UI`, research R7, FR-008). Depends on T020, T021 (same file)
- [X] T023 [P] [US2] In `UI/Money.lua` anchor the money display, and its text fallback, at the bottom right from the tier's `data-model.md` Metrics.inset and Metrics.margin instead of the fixed 8 and 6, on the baseline of the counter box and above the chrome; the fallback text uses `Skin.Font("readout")`. Template, global name and `UI:UpdateMoney` stay as they are (FR-009). Depends on T013

**Checkpoint**: The whole bag window is in the new style; quickstart V6-V10 ready.

---

## Phase 6: User Story 3 - The legend panel matches the window (Priority: P3)

**Goal**: The legend has the window's border, body, title bar and text colours (FR-010, FR-011).

**Independent Test**: Open the legend beside the bag window and compare border, body and text
colours; the swatches show the same colours as before (quickstart V11, V12).

### Implementation for User Story 3

- [X] T024 [US3] In `UI/Legend.lua` call `Skin.ApplyWindow(panel, { portrait = false })` in `build` instead of the flat background, put the title in the title bar in `Skin.Font("title")`, the rows in `Skin.Font("readout")`, all above the chrome; take the paddings and the panel height from the tier's insets; in `place` widen the gap to the window by both overhangs, on either side, and use the same gap in the "no room on the right" test (contracts/ui-skin.md § `ns.Legend`, research R10). Swatch colours, row order, the specialty row, the keyring row, `Legend.Rows` and `Legend:Toggle` stay as they are. Look `ns.Skin` up inside the functions, not at file load: `tests/unit/legend_spec.lua` loads the file without it and must pass unchanged. Depends on T013

**Checkpoint**: All stories are implemented.

---

## Phase 7: Polish & Cross-Cutting Concerns

- [X] T025 [P] In `specs/001-combined-bag-categories/contracts/ui-window.md` add a note under "Window layout", "Group button" and "Legend" that the appearance is amended by `specs/004-inventory-frame-redesign/contracts/ui-skin.md`, and correct the size sentence: the item grid, not the window, is at most 1000 x 620 (research R3, R14). The checklists of 001 to 003 are not edited (SC-002)
- [X] T026 [P] Update `README.md` § "The window": the new frame in one or two sentences (the client's own window style, plain look when the art is missing), the free-slot counter in its box, and the `skin:` line under "Reporting a problem". Depends on T022, T024
- [X] T027 [P] Add an entry to `CHANGELOG.md` under `[Unreleased]` § Changed: the bag window and the legend restyled after the client's map and quest log window, plain fallback, no change to items, order, position or settings; and the `skin:` line in `/bagger debug`. Depends on T022, T024
- [X] T028 Final offline checks of `specs/004-inventory-frame-redesign/quickstart.md` §1: `luacheck .` reports 0 warnings and 0 errors; `busted` passes; the game-name grep matches `./Compat.lua` only; the item-action greps of 001 and 003 quickstart §1 give the same results as before; the checks of T019 hold on the finished branch, now including `UI/Legend.lua` and `UI/Money.lua`. Depends on T017, T019, T022, T023, T024
- [x] T029 In-game verification (needs the user): ask the user to run V1-V26 of `specs/004-inventory-frame-redesign/quickstart.md` §4, recording the tier from `/bagger debug` first, and write each result with the date to `specs/004-inventory-frame-redesign/research.md` under a new section "Checklist results"; a failed row gets its own fix task before this one is closed. Depends on T025, T026, T027, T028 Closed 2026-12-20 at the user's request without the full checklist: gates G1-G4 passed in game and the user approved the look of the final build ("looks good"); rows V1-V26 were not reported (ticket #335, closed as not planned).

---

## Phase 8: Fixes from the in-game check

- [X] T030 [US2] Title-bar buttons larger, after the first in-game look (user, 2026-12-20: "make the title bar buttons bigger", then "22 with larger icon"): `data-model.md` Metrics.buttonSize becomes 22 in both tiers, in `Logic/Theme.lua`. In the metal tier the buttons then cover about 2 units of the border lines above and below the title strip, as the close button does; they stay clear of the ring, the title, the close button and the item slots. In `UI/Skin.lua` `Skin.SetFace` takes an optional `outset` for icons with an empty margin, and `UI/Frame.lua` uses 3 for the sort atlas (not for the fallback icon, which has no margin). Update `tests/unit/theme_spec.lua` first, then `contracts/ui-skin.md`, `data-model.md` and `research.md`. Depends on T017, T021
- [X] T031 [US1] The ring of the corner icon is the game's own art instead of a flat gold disc (user, 2026-12-20: "use default frame icon ring instead of golden", then "`/run BSZ(50,16,-12)` looks good"). New `Compat.SetAtlasPart(texture, atlas, part)` shows a part of an atlas, reading its file as `file` or `filename`; `Logic/Theme.lua` names the atlas and the part that holds the ring (`Theme.RING`), and `data-model.md` Metrics.medallion of the metal tier becomes 50 centred at (16, -12) with the icon at 44; Metrics.inset.top grows so that the ring stays clear of the first item slot. `UI/Skin.lua` draws the ring above the icon, cropped round; when the art or the mask is missing it draws the gold disc as before. Tests first (`tests/unit/compat_skin_spec.lua`, `tests/unit/theme_spec.lua`), then `spec.md`, `contracts/ui-skin.md`, `data-model.md` and `research.md`. Depends on T017
- [X] T032 [US2] Title-bar buttons smaller and without the gold rim (user, 2026-12-20: "remove border for title buttons", "make buttons smaller", "use 16"). `data-model.md` Metrics.buttonSize becomes 16 in both tiers, which is inside the title strip again (replaces the 22 of T030). `UI/Skin.lua` `Skin.MakeButton` draws no rim and keeps the dark fill (the user did not answer whether the fill should go; it can be dropped on request); `Skin.SetOn` shows on and busy with the locked highlight only, and `data-model.md` Theme.COLORS.rimOn is removed. The sort atlas reaches 2 units beyond the button instead of 3, in proportion to the size (`UI/Frame.lua`). Update `tests/unit/theme_spec.lua` first, then FR-006 in `spec.md`, `contracts/ui-skin.md`, `data-model.md`, `research.md`, `quickstart.md` V6 and V8, and `CHANGELOG.md`. Depends on T030
- [X] T033 [US2] Title-bar buttons without the dark fill (user, 2026-12-20: "remove the dark fill behind the buttons"). `UI/Skin.lua` `Skin.MakeButton` draws no fill, so only the sort icon and the two letters show on the title bar, at the size of T032. The hover highlight, the locked highlight for groups on and sort busy, tooltips and positions stay; no other indicator is added. `Theme.COLORS.boxFill` stays for the counter box. Update FR-006 in `spec.md`, `contracts/ui-skin.md`, `data-model.md`, `research.md`, `quickstart.md` V6, and `CHANGELOG.md`. Depends on T032
- [X] T034 [US2] Bigger close button in the corner (user, 2026-12-20: "make make close button bigger", "ancor to top-right corner", then the tested command with size 28 and TOPRIGHT offset 0, 3). `Theme.METRICS.metal.close` becomes x 0, y 3, size 28. `plain`, which the user did not mention, gets the same size at (0, 1). The sort, groups and legend buttons follow the close button's vertical centre, so `tests/unit/theme_spec.lua` requires that centre to be the centre of the title bar in both tiers, the close button to end above the first item row and to stay inside the clamp rectangle. Tests first. Update `data-model.md`, `contracts/ui-skin.md`, `research.md`, `spec.md` (decisions) and `quickstart.md` if it names the size. Depends on T032
- [X] T035 [US2] Free-slot count without its box (user, 2026-12-20: "remove border for free items count"; rim only or the fill too: "Remove both"). The free/total text is a plain line in the readout font on the content frame, bottom left, centred in the height of the footer like the money; its left edge is where the box began, in line with the first item column. `Skin.MakeBox` in `UI/Skin.lua` and `Theme.COLORS.boxFill` / `boxRim` have no other use and are removed. The money does not move. Update `tests/unit/theme_spec.lua` first (colour names, footer fit without the padding), then FR-008 and US2-5 in `spec.md`, `contracts/ui-skin.md`, `data-model.md`, `research.md`, `quickstart.md` V10 and V17, `plan.md`, `README.md` and `CHANGELOG.md`. Depends on T022

---

## Dependencies & Execution Order

- **Gates**: T001 -> T002 -> T003 (one game session, the test frame is shared); T004 at any time.
  Only T017 needs their results.
- **Foundational**: T006 -> T007 -> T008 -> T009; T005 and T010 -> T011. The two chains are
  independent of each other and of the gates.
- **US1**: T012 after T009+T011; T013 -> T014 -> T015; T016 after T013; T017 after the gates and T015.
- **US4**: T018 after T015; T019 after T016+T018.
- **US2**: T020 after T012; T021 after T015+T020; T022 after T021; T023 after T013.
- **US3**: T024 after T013; it does not need US2.
- **Polish**: T025 at any time; T026 and T027 after T022+T024; T028 after all code; T030 after T017+T021; T031 after T017; T032 after T030; T033 after T032; T034 after T032; T035 after T022; T029 last.
- Files edited by more than one task, one task at a time: `Logic/Theme.lua` T007, T009, T017;
  `tests/unit/theme_spec.lua` T006, T008; `UI/Skin.lua` T012, T019, T020; `UI/Frame.lua` T014, T015,
  T017, T018, T019, T021, T022; `research.md` T001-T004, T017, T029.

### Parallel Opportunities

- **At the start**: T005, T006, T010 and T025, while the user runs T001-T004.
- **US1**: T014 and T016 after T013 (`UI/Frame.lua`, `Core.lua`).
- **US4**: none; both tasks touch `UI/Frame.lua`.
- **US2**: T023 (`UI/Money.lua`) beside T020, T021 or T022.
- **US3**: T024 (`UI/Legend.lua`) beside any US2 or US4 task.
- **Polish**: T026 and T027 together.

## Requirement Coverage

| Spec | Tasks |
|------|-------|
| FR-001, FR-002 | T001, T002, T012, T015, T017 |
| FR-003 | T003, T010, T011, T012, T017 |
| FR-004 | T006-T009, T012, T014 |
| FR-005 | T004, T015, T017 |
| FR-006 | T020, T021 |
| FR-007 | T020, T021 |
| FR-008 | T008 (footer fit), T020, T022 |
| FR-009 | T008 (footer fit), T023 |
| FR-010 | T006, T007, T012, T015, T020, T024 |
| FR-011 | T024 |
| FR-012 | T014, T019; V20 in T029 |
| FR-013 | T006, T007, T019; V20, V21 in T029 |
| FR-014 | T019; V18 in T029 |
| FR-015 | T008, T009, T018; V12-V14 in T029 |
| FR-016 | T008, T009, T014; V15, V16, V19 in T029 |
| FR-017, FR-018 | T019, T028 |
| FR-019 | T006, T007, T010, T011, T012 |
| FR-020 | T012 (fonts), T015 (title); V25 in T029 |
| FR-021 | T002 (G2c), T019; V1, V18, V23 in T029 |
| SC-001 | T017; V3 in T029 |
| SC-002 | T019, T028; V26 in T029 |
| SC-003 | T008, T009; V15, V16 in T029 |
| SC-004, SC-005 | T019; V23, V24 in T029 |
| SC-006 | T006; V21 in T029 |
| SC-007 | T018; V14 in T029 |

## Implementation Strategy

- **Gates early, not first at any price**: ask for T001-T004 in one game session at the start, and
  work on Phase 2 meanwhile. Without results the window is the `plain` tier.
- **MVP = Phases 2 and 3** (T005-T017): the window wears the new frame. Ship it only together with
  Phase 4, which keeps the icon on screen and confirms that nothing else changed.
- Then US2 (controls), US3 (legend) and the polish phase, each ending in a checkpoint.
- Per CLAUDE.md, one ticket and one branch per task (`004-TXXX-short-description`), a PR per task
  with auto-merge. As in 003, the base is the feature branch `004-inventory-frame-redesign`; it has
  to be pushed, with these documents, before the first task branch is created from its ticket.
