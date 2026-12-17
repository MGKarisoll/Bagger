# Implementation Plan: Combined Bag with Item Categories

**Branch**: `001-combined-bag-categories` | **Date**: 2026-12-17 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/001-combined-bag-categories/spec.md`

## Summary

Replace the default bag frames with one movable `BaggerFrame` that shows every slot of the backpack
and the equipped bags. Items are grouped by category (Quest items, Equipment, Consumables,
Crafting materials, Miscellaneous, Junk), each item marked with corner brackets in its category
colour, followed by the empty slots, a free-slot counter and a money display. The groups are
concatenated into one continuous grid with no names; a title-bar button (persisted per
character) switches "separate groups" on, so each group starts a new row (FR-017). Empty slots of specialty bags are dimmed, placed last
and left out of the free-slot count (R13).

Technical approach:
- Bag opening is taken over with `hooksecurefunc` post-hooks; no Blizzard globals are overwritten.
- Item buttons are pooled `ContainerFrameItemButtonTemplate` buttons, so every default interaction,
  including use in combat, keeps working.
- Classification is a pure function of numeric class/subclass IDs, quality and quest flags, so it is
  locale-independent (ruRU client).
- Updates are batched through `BAG_UPDATE_DELAYED`. Re-layout is deferred while in combat.
- A small `Compat` shim isolates differences between `C_Container` and the legacy API, because the
  client build is not yet confirmed.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded); no XML needed (templates are inherited through
`CreateFrame`)

**Primary Dependencies**: WoW Forever client API only. Client build / `## Interface:` value is
resolved at runtime and must be recorded via quickstart §3 (research R1). No third-party libraries
(R12).

**Storage**: `BaggerDB` SavedVariables, v1, per-character position (R10,
[contracts/saved-variables.md](./contracts/saved-variables.md))

**Testing**: `busted` unit tests for the pure modules (`tests/unit/`), `luacheck` lint, and the
in-game manual checklist ([quickstart.md](./quickstart.md) §4)

**Target Platform**: WoW Forever client (Classic-Era-style engine, ruRU locale verified; enUS must
behave identically)

**Project Type**: Game UI add-on (single addon folder)

**Performance Goals**: The window opens with no visible frame hitch on a full inventory (up to 180
slots), well under 250 ms (SC-002); the working target is a full refresh under 50 ms, measured
with `debugprofilestop()` and reported by `/bagger debug`. Each event costs O(changed slots), and a
re-layout costs O(total slots). The window is at most 1000 × 620 UI units and scales down only
for bags larger than 36 slots (data-model.md § Layout).

**Constraints**: No protected actions or frame moves in combat (Principle II). No item actions
without a player click (Principle III). Event-driven updates with no `OnUpdate` polling, and pooled
buttons (Principle IV). Locale-independent classification (FR-012a).

**Scale/Scope**: 1 window, 6 categories, at most 5 carried containers × 36 slots, 14 Lua
files

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | How the design complies |
|---|---|---|
| I. Client API Fidelity | ✅ Pass, with verification items | Every uncertain container, item-info, quest-info and bag-family API goes through `Compat` with a feature check and fallback (R2–R4, R13); the bag functions to hook, the button template, the events and the money frame are feature-checked where they are used (R5–R7, R9). Uncertain calls are listed as **VERIFY IN-GAME** with `/run` checks in quickstart §3. The interface value TODO stays open until the user records it (R1). |
| II. Combat-Safe & Taint-Free | ✅ Pass | Only `hooksecurefunc` post-hooks, no global overwrites (R5). Buttons use the secure Blizzard item template and are pre-created at login (R6). `SetPoint`/`Show`/`Hide` on buttons only outside `InCombatLockdown()`, otherwise deferred to `PLAYER_REGEN_ENABLED` (R7, FR-014a). |
| III. Non-Destructive Item Handling | ✅ Pass | No code path moves, sells or uses items. All actions come from the template's click handlers. No sorting in this feature. Locked items are not reclassified. |
| IV. Lightweight Performance | ✅ Pass | Dirty-bag batching through `BAG_UPDATE_DELAYED`. Cosmetic events touch only affected buttons. The button pool is reused. No `OnUpdate` except a self-removing one-frame fallback (R7). |
| V. Simplicity & Self-Containment | ✅ Pass | No libraries. The only globals are `BaggerFrame` and `BaggerDB`, plus `SLASH_BAGGER1` for `/bagger`. Legend and debug slash command are the only extras, and both trace to FR-012 and Principle I verification. |
| Workflow gates | ✅ Planned | luacheck plus busted for pure logic (Categories, Classifier, Layout, DB). The in-game checklist covers login/reload, combat, full inventory and vendor/bank/mail; the interrupted-sort check is N/A because this feature has no sorting. `.toc` `## Version:` and a CHANGELOG entry are part of release. |

**Post-design re-check (after Phase 1)**: ✅ The design artifacts introduce no new violations. The
only open items are the in-game verifications, which Principle I expects to be resolved before
"done", not before planning.

## Project Structure

### Documentation (this feature)

```text
specs/001-combined-bag-categories/
├── plan.md              # This file
├── research.md          # Phase 0: decisions R1–R13
├── data-model.md        # Phase 1: entities, classification rules, state
├── quickstart.md        # Phase 1: lint/test commands, API checks, in-game checklist
├── contracts/
│   ├── ui-window.md     # Player-facing window behaviour
│   ├── modules.md       # Internal module interfaces
│   └── saved-variables.md
├── checklists/requirements.md
└── tasks.md             # Phase 2 (/speckit-tasks)
```

### Source Code (repository root)

```text
Bagger.toc                  # ## Interface (TODO R1), ## SavedVariables: BaggerDB, load order
Locale/
├── enUS.lua                # Default strings (ns.L)
└── ruRU.lua                # Overrides when GetLocale() == "ruRU"
Logic/                      # Pure, unit-tested: no WoW API calls
├── Categories.lua          # Category defs, colours, class/subclass table
├── Classifier.lua          # Classify(facts) -> key, pending
├── Layout.lua              # Group + Compute positions (flat or separated groups)
└── DB.lua                  # Migrate (schema v2), CharKey, separateGroups
Compat.lua                  # C_Container / legacy shim, quest info, item instant info, bag family
Inventory.lua               # Slot table, events, dirty batching, combat deferral
UI/
├── Frame.lua               # BaggerFrame, drag/save position, footer, hooks (R5)
├── ItemButtons.lua         # Button pool, bag holders, corner brackets, specialty dimming, refresh
├── Legend.lua
└── Money.lua
Core.lua                    # ADDON_LOADED / PLAYER_LOGIN wiring, /bagger

tests/
├── helpers/load.lua        # Loads a Logic/*.lua file with (addonName, ns) varargs
└── unit/
    ├── categories_spec.lua
    ├── classifier_spec.lua
    ├── layout_spec.lua
    └── db_spec.lua

.busted                     # ROOT = tests/unit
.luacheckrc                 # std lua51 + WoW read_globals
CHANGELOG.md
```

**Structure Decision**: The repository root is the addon folder (link or copy it to
`Interface/AddOns/Bagger`); the Spec Kit docs, tests and tooling config sit beside the addon files
and are harmless in the client. Pure logic is separated into `Logic/` so busted can load it without the game (constitution workflow gate).

## Amendment 2026-12-17: flat layout and group toggle (FR-014, FR-017)

- **Why**: in-game testing of the section headers showed the names are unnecessary (the brackets
  and legend identify categories) and waste space; the player wants one continuous grid.
- **Layout**: `Layout.Compute` gains `opts.separateGroups` (default false = flat) and drops header
  positions; `ColumnsFor` takes the flag. `UI/Sections.lua` (header pool) is deleted together with
  `ns.Sections`, its spec and its `.toc` line; the `EMPTY` locale key goes with it.
- **Persistence**: the choice is per character in `BaggerDB.chars[key].separateGroups`, like the
  window position (FR-007 precedent), so schema v2 with a v1 → v2 migration step; a missing value
  means off. No new global.
- **Constitution**: Principle I: only frame API already in use (`CreateFrame` Button,
  `LockHighlight`, `GameTooltip`), no new client API to verify beyond `LockHighlight`
  (quickstart §4 row 25). Principle II: the click changes a SavedVariables flag and calls
  `ns.UI:Refresh`, which already defers positioning to `PLAYER_REGEN_ENABLED`. Principle III: no
  item action. Principle IV: no new events, no `OnUpdate`; one button, no new pool. Principle V:
  strings through `ns.L`; no new global.

## Complexity Tracking

No constitution violations. This section is intentionally empty.

## Open Verification Items (carry into tasks)

1. Record the client build and `## Interface:` value (R1; resolves the constitution TODO).
2. Confirm which Compat paths are active: `C_Container`, `GetItemInfoInstant`, quest info API
   (R2–R4).
3. Confirm `ContainerFrameItemButtonTemplate` and its parent-ID convention, and that it can be used
   in combat (R6).
4. Confirm `BAG_UPDATE_DELAYED` and `SmallMoneyFrameTemplate` exist (R7, R9).
5. Confirm `GetItemInfo` returns class/subclass IDs (returns 12/13) when `GetItemInfoInstant` is
   missing (R3).
6. Confirm which bag functions exist to hook (R5), and that `GET_ITEM_INFO_RECEIVED`,
   `QUEST_ACCEPTED`, `QUEST_REMOVED`, `C_Timer` and `debugprofilestop` exist (R4, R7).
7. Confirm the item-button template is not protected, so the window can open and close in
   combat (R6 § Window in combat), and which item-button helper functions exist (R6).
8. Confirm a bag-family API exists (`GetContainerNumFreeSlots`, R13), and that the game closes
   only the bags it opened itself when a vendor, bank, mail, auction or trade window closes (R5,
   FR-002a).

Each item has a `/run` check in quickstart §3 or a row in §4 (the template's parent-ID convention
and in-combat use are covered by rows 2 and 11; the bag family by §3 and row 24; the game's own
opening and closing by rows 22 and 23).
