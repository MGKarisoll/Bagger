# Implementation Plan: Item Slot Redesign

**Branch**: `005-item-slot-redesign` | **Date**: 2026-12-20 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/005-item-slot-redesign/spec.md`

## Summary

Make the item slots look like the client's own: the client's slot background and border on every
slot, and the client's quality mark for common and better items (uncommon and better until the gates;
see research § Gate results, T002). Slot size, positions, category
brackets, count, cooldown, dimming and all item handling stay as they are.

Technical approach (research R1-R11): a pure module `ns.SlotLook` lists the client art per piece
(background, border, quality), chooses art or the plain version for each piece once per session, and
maps a numeric quality to a colour. `ns.Compat` answers whether art exists and supplies the client's
colour tables. `UI/ItemButtons.lua` draws the three pieces with textures of its own on the existing
pooled buttons. One small change in `Inventory.lua` redraws a slot whose item data arrives late.

**Gates** (quickstart §3, G1-G5) are the first tasks. None blocks the feature: each chooses between
client art and a plain version, or supplies a size.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none (no third-party libraries; WoW Forever 1.60.1, Interface 16001)

**Storage**: N/A - no SavedVariables change (`BaggerDB` schema stays at version 2)

**Testing**: busted (`slotlook_spec.lua`, `compat_slotart_spec.lua` new; `itembuttons_spec.lua`,
`inventory_spec.lua`, `core_spec.lua` extended), luacheck; in-game checklist for everything that
touches the client

**Target Platform**: WoW Forever client 1.60.1 (ruRU and enUS)

**Project Type**: single project (WoW addon; repository root is the addon folder)

**Performance Goals**: no visible delay on open (SC-007); with client art no more textures per slot
than today; no allocation per slot and refresh for the look or the colours

**Constraints**: textures only on the secure-template buttons; no new event, timer, hook, global,
setting or locale key; client art scaled to the 37-unit slot, its visible part at most 1 unit beyond
it; new client names only in `Compat.lua`

**Scale/Scope**: 1 new Lua file, 4 changed Lua files (`Compat.lua`, `Inventory.lua`,
`UI/ItemButtons.lua`, `Core.lua`), `.toc`, `.luacheckrc`, 2 new and 3 extended test files, README,
CHANGELOG, notes in two 001 documents; about 230 slots at most

**Unverified client behaviour (gates, quickstart §3)**: G1 which atlases and files exist and how a
missing file shows; G2 what the template and the client's own slots use; G3 whether the border is
part of the background art, else its size; G4 border-style or glow-style quality mark and the colour
table; G5 the size of the highlights

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS with gates. New client names: `GetFileIDFromPath`, `BAG_ITEM_QUALITY_COLORS`, and art names. Each is feature-checked in `ns.Compat` and has a `/run` check. With every check failing, the slots are plain, drawn with calls the addon already uses. One limit: a missing *file* may not be detectable at run time, so files are listed only after a gate has shown them (research R2). |
| II. Combat-safe, taint-free | PASS - only textures on the slot buttons are created, shown, hidden and coloured, as today in combat. No button is moved, resized, shown or hidden by this feature; no new hook; no Blizzard global or helper is overwritten or called for the mark. The secure template stays. |
| III. Non-destructive | PASS - no item call is added or changed; the greps of 001 and 003 quickstart §1 keep their results. |
| IV. Lightweight performance | PASS - no event, timer or `OnUpdate`; buttons stay pooled, textures are created once per button and reused; the look and the colour sources are cached once. The added redraw on `GET_ITEM_INFO_RECEIVED` covers only the slots that event re-read. |
| V. Simplicity | PASS - no library, setting, global or locale key. One new file, for the pure decisions the constitution wants testable. The plain versions are required by FR-011. |

**Quality gates (constitution § Development Workflow)**: `luacheck` clean and `busted` green after
every Lua change (quickstart §1); the choice, threshold, colour lookup and art sizes are pure and
unit-tested; the in-game checklist (quickstart §4) covers login/reload without errors (V1), in and
out of combat (V12), a full inventory (V15), bank/vendor/mail and an interrupted sort (V13).

**Post-design re-check** (after Phase 1): unchanged, all PASS. The design adds three `Compat`
functions and no other client surface. Complexity Tracking is empty.

## Project Structure

### Documentation (this feature)

```text
specs/005-item-slot-redesign/
├── plan.md
├── research.md               # R1-R11, gate results (empty until run)
├── data-model.md
├── quickstart.md             # §3 gates G1-G5, §4 in-game checklist V1-V19
├── contracts/
│   └── item-slots.md         # player-facing slot; ns.SlotLook; amendments to Compat, ItemButtons, Inventory, Core
├── checklists/requirements.md
└── tasks.md                  # /speckit-tasks (not created by /speckit-plan)
```

### Source Code (repository root)

```text
Bagger.toc               # add Logic/SlotLook.lua (after Logic/Theme.lua)
Logic/SlotLook.lua       # NEW, pure: CANDIDATES, MIN_QUALITY; Choose, Drop, QualityColor, Describe
Compat.lua               # HasArt, SetArt, QualityColorSources
UI/ItemButtons.lua       # background, border and quality mark from the look; IconBorder suppressed;
                         # ART_CANDIDATES, tryCandidate, applyArt, emptySlotArt removed
Inventory.lua            # OnItemInfo redraws re-read slots; also re-reads slots without a quality
Core.lua                 # three slot lines in /bagger debug instead of "empty slot art:"
.luacheckrc              # new read_globals: GetFileIDFromPath, ITEM_QUALITY_COLORS, BAG_ITEM_QUALITY_COLORS
tests/unit/slotlook_spec.lua        # NEW
tests/unit/compat_slotart_spec.lua  # NEW
tests/unit/itembuttons_spec.lua     # the background, frame and diagnostic cases follow the new look
tests/unit/inventory_spec.lua, tests/unit/core_spec.lua   # extended
README.md, CHANGELOG.md
specs/001-combined-bag-categories/contracts/ui-window.md, quickstart.md   # notes (research R11)
```

**Structure Decision**: keep the 001 structure. `Logic/SlotLook.lua` is separate from
`Logic/Theme.lua` because the window has one tier while the slot pieces are chosen one by one
(research R1). Drawing stays in `UI/ItemButtons.lua`, which owns every texture of a slot.
`Logic/Layout.lua`, `Logic/Theme.lua` and `UI/Skin.lua` are deliberately not in the list.

## Requirement coverage

| Spec | Where it is met |
|------|-----------------|
| FR-001, FR-004 | research R3; G1a, G2b, G3a; V2, V4 |
| FR-002, FR-003 | research R4; `SlotLook.Choose`; G1b, G2b, G3; V2, V3 |
| FR-005 | research R8; G5; V5 |
| FR-006, FR-007 | research R6; `SlotLook.QualityColor`; `slotlook_spec.lua`; G2b, G4; V6 |
| FR-008, FR-010 | research R5; data-model § Layers; G2a; V6, V9, V11 |
| FR-009 | data-model § Quality colour; research R7 (`Inventory.OnItemInfo`); V7, V8, V14 |
| FR-011 | research R1, R2; data-model § Slot look, § Plain versions; V16, V17 |
| FR-012 | research R10; `SlotLook.Describe`; V1 |
| FR-013 to FR-015 | `Logic/Layout.lua`, brackets, count, cooldown and dimming untouched; V9 to V11 |
| FR-016 | research R9; contract § Unchanged; V12, V13 |
| FR-017 | no setting or string in any contract section; numeric quality only; V18 |
| SC-001 to SC-007 | V2; V6; V10; V19; V8; V16; V15 |

## Implementation order (for /speckit-tasks)

1. Gates G1-G5 in game; record the results in research.md.
2. `Logic/SlotLook.lua` with its tests; art records and their numbers from the gates.
3. `Compat` additions with their tests.
4. `UI/ItemButtons.lua`: background and border (US1).
5. `UI/ItemButtons.lua`: quality mark; `Inventory.OnItemInfo` (US2).
6. Debug lines, `.toc`, `.luacheckrc` (with the step that first needs them), README, CHANGELOG, 001
   notes.
7. In-game checklist V1-V19 (US1 to US3).

If the gates are not run first, steps 2 to 6 can still be done: the background is
`bags-item-slot64`, the border and the quality mark are plain, and the results only edit
`SlotLook.CANDIDATES` later (and `HasArt`, the suppressed fields or the highlight, if G1b, G2a or G5
say so).

## Complexity Tracking

No constitution violation to justify.
