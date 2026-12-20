# Implementation Plan: Inventory Frame Redesign

**Branch**: `004-inventory-frame-redesign` | **Date**: 2026-12-20 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/004-inventory-frame-redesign/spec.md`

## Summary

Restyle the bag window and the legend panel after the client's map and quest log window: a grey
metallic border, a dark title bar, a round bag icon in the top-left corner, the standard red and
gold close button, three identical gold-rimmed title-bar buttons, the free-slot count in a small
box, and the client's gold / white / grey text colours. Items, order, columns, colours, combat
behaviour and the saved position do not change, and nothing new can be clicked or configured.

Technical approach (research R1-R14): a pure module `ns.Theme` holds colours, font candidates and
per-tier metrics and decides the look ("tier"); a WoW-facing module `ns.Skin` draws it. Tier
`metal` uses the game's own nine-piece frame art through the game's frame helper, reached only
through `ns.Compat`; tier `plain` draws lines and strips in solid colours and always works. The
chrome sits outside the item grid: `Logic/Layout.lua` is not touched, and the window size and the
grid origin come from the tier's insets. Chrome is built once from non-secure frames; no event,
timer or saved setting is added.

**Gates** (quickstart §3, G1-G4) are the first tasks. None blocks the feature: each chooses
between the game's art and the plain fallback, and G2 supplies the metal tier's numbers.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none (no third-party libraries; WoW Forever 1.60.1, Interface 16001)

**Storage**: N/A - no SavedVariables change (`BaggerDB` schema stays at version 2)

**Testing**: busted (`tests/unit/theme_spec.lua` and `compat_skin_spec.lua` new; `core_spec.lua`
extended), luacheck; in-game checklist for everything that touches the client

**Target Platform**: WoW Forever client 1.60.1 (ruRU and enUS)

**Project Type**: single project (WoW addon; repository root is the addon folder)

**Performance Goals**: no added work per refresh beyond one text-box resize; chrome built once
per session (about 30 textures and 3 frames for the window, about 12 textures for the legend on
first use); no visible delay on open (SC-005)

**Constraints**: appearance only; no `OnUpdate`, event or timer; no secure frame created, moved,
shown or hidden by this feature; game frame-helper and portrait names only in `Compat.lua`; no
new global; no new locale key; the item grid exactly as `ns.Layout` returns it

**Scale/Scope**: 2 new Lua files, 5 changed Lua files (`Compat.lua`, `Core.lua`, `UI/Frame.lua`,
`UI/Legend.lua`, `UI/Money.lua`), `.toc`, `.luacheckrc`, 2 new and 1 extended test file, README,
CHANGELOG, a note in the 001 window contract

**Unverified client behaviour (gates, quickstart §3)**: G1 the frame helper, the two layouts and
their atlases exist; G2 the metal frame's look on a test frame, its insets and overhang, and no
taint in combat; G3 which round-crop function exists and that the bag icon shows; G4 the standard
close button's look

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS with gates. New client names: `NineSliceUtil` (`ApplyLayoutByName`, `GetLayout`), `NineSliceLayouts`, `SetPortraitToTexture`, `CreateMaskTexture`, `SetClampRectInsets`, the metal frame atlases. Each is feature-checked with a working fallback (the `plain` tier, the square icon, the unclamped overhang), the helper and portrait names are routed through `ns.Compat`, and each has a `/run` check (G1-G4). Nothing is assumed to exist: with every check failing the window is the `plain` tier, built only from calls the addon already uses. |
| II. Combat-safe, taint-free | PASS - every new frame is unnamed, non-secure and built once; the decoration takes no mouse input. After build the only frame calls are the ones `layoutAll` already makes out of combat (`SetSize`, item `SetPoint`), plus text and size of the non-secure counter box. No hook, no Blizzard global overwritten. Item buttons keep the secure template and are not restyled. The game's frame helper runs once on our own frame; G2c checks it in combat. |
| III. Non-destructive | PASS - no item call is added or changed; the greps of 001 and 003 quickstart §1 keep their results. |
| IV. Lightweight performance | PASS - no event, timer or `OnUpdate`; nothing created per refresh; no cache. |
| V. Simplicity | PASS - no library, no setting, no global, no locale key. Two tiers, not a theme system: one is the request, the other is the fallback FR-019 requires. Two new files: pure constants and decisions, and the drawing code. |

**Quality gates (constitution § Development Workflow)**: `luacheck` clean and `busted` green after
every Lua change (quickstart §1); the tier decision, all geometry and the colour checks are pure
(`Logic/Theme.lua`) and unit-tested; the in-game checklist (quickstart §4) covers login/reload
without errors (V1), the window in and out of combat (V18, V19), a full inventory (V16),
bank/vendor/mail (V22) and an interrupted sort (V9, and the 003 checklist through V26).

**Post-design re-check** (after Phase 1): unchanged, all PASS. The design adds three `Compat`
functions and no other client surface. No violation to justify; Complexity Tracking is empty.

## Project Structure

### Documentation (this feature)

```text
specs/004-inventory-frame-redesign/
├── plan.md
├── research.md               # R1-R14, gate results (empty until run)
├── data-model.md
├── quickstart.md             # §3 gates G1-G4, §4 in-game checklist V1-V26
├── contracts/
│   └── ui-skin.md            # player-facing look; ns.Theme, ns.Skin; amendments to Compat, UI, Legend, Core
├── checklists/requirements.md
└── tasks.md                  # /speckit-tasks (not created by /speckit-plan)
```

### Source Code (repository root)

```text
Bagger.toc               # add Logic/Theme.lua (after Logic/Layout.lua) and UI/Skin.lua (before UI/Frame.lua)
Logic/Theme.lua          # NEW, pure: COLORS, FONTS, ICON, layout and atlas names, METRICS; PickTier, WindowSize,
                         # GridOrigin, ClampInsets, TitleWidth, PickFont
UI/Skin.lua              # NEW, WoW-facing: Tier, ApplyWindow, MakeButton, SetFace, SetOn, MakeBox, Font
Compat.lua               # HasNineSlice, ApplyNineSlice, SetPortrait
UI/Frame.lua             # BuildFrame uses the skin; buttons via Skin.MakeButton; title anchored both sides;
                         # counter box; layoutAll uses Theme.GridOrigin / Theme.WindowSize; clamp insets;
                         # TITLE_HEIGHT and FOOTER_HEIGHT removed
UI/Legend.lua            # same skin, title in the title bar, row font, paddings from the tier
UI/Money.lua             # anchor from the tier's inset
Core.lua                 # "skin:" line in /bagger debug
.luacheckrc              # new read_globals: NineSliceUtil, NineSliceLayouts, SetPortraitToTexture
tests/unit/theme_spec.lua        # NEW
tests/unit/compat_skin_spec.lua  # NEW (HasNineSlice, ApplyNineSlice, SetPortrait with stubs)
tests/unit/core_spec.lua         # extended (debug line)
README.md, CHANGELOG.md
specs/001-combined-bag-categories/contracts/ui-window.md   # note: appearance amended by 004 (research R14)
```

**Structure Decision**: keep the 001 structure. Everything that can be decided without the client
(tier choice, sizes, clamp, title width, colours) is in `Logic/Theme.lua`; `UI/Skin.lua` only
creates frames and textures from it. `Logic/Layout.lua` is deliberately not in the list.

## Requirement coverage

| Spec | Where it is met |
|------|-----------------|
| FR-001, FR-002, FR-019 | research R1, R2; contract § Player-facing window, § `ns.Skin`; G1, G2; V2, V3 |
| FR-003 | research R4; `Compat.SetPortrait`; G3; V2, V13 |
| FR-004, FR-016 | research R3; data-model § Metrics, § Derived; `theme_spec.lua`; V4, V15, V16, V19 |
| FR-005 | research R5; G4; V5 |
| FR-006, FR-007 | research R6; contract § `ns.Skin` (`MakeButton`, `SetFace`, `SetOn`); V6-V9 |
| FR-008, FR-009 | research R7; `Skin.MakeBox`; footer-fit unit test; V10, V17 |
| FR-010, FR-020 | research R8; `Theme.FONTS`, `Skin.Font`; V11, V25 |
| FR-011 | research R10; contract § Legend panel; V11, V12 |
| FR-012, FR-013 | `Logic/Layout.lua` and item buttons untouched; contrast unit test; V20, V21 |
| FR-014, FR-021 | research R11; V1, V18, V23 |
| FR-015 | research R3 (saved anchor, clamp); `Theme.ClampInsets`; V12-V14 |
| FR-017, FR-018 | contract § Unchanged; no new button, key or setting in any contract section |
| SC-001 to SC-007 | V3; V26; V15 and V16 plus `theme_spec.lua`; V23; V24; V21; V14 |

## Implementation order (for /speckit-tasks)

1. Gates G1-G4 in game; record results in research.md and fill `METAL_ATLASES` and the metal
   metrics from them.
2. `Logic/Theme.lua` with its tests (US1 foundation).
3. `Compat` additions with their tests.
4. `UI/Skin.lua`; `UI/Frame.lua` chrome, title, close button, grid origin, window size, clamp
   (US1, US4).
5. Title-bar buttons, counter box, money anchor (US2).
6. Legend (US3).
7. Debug line, `.toc`, `.luacheckrc`, README, CHANGELOG, 001 contract note.
8. In-game checklist V1-V26.

## Complexity Tracking

No constitution violation to justify.
