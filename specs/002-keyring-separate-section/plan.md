# Implementation Plan: Keyring as a Separate Section

**Branch**: `002-keyring-separate-section` | **Date**: 2026-12-19 | **Spec**: [spec.md](./spec.md)

## Summary

Make the keyring's slots one visually separate block in the combined window in **both** display
modes. Technical approach (research R1-R4): `ns.Inventory` tags keyring slot records
(`keyring = true`); `ns.Layout.Group` pulls them out of the category and EMPTY sections into a final
`KEYRING` section marked as a *block*; `ns.Layout.Compute` starts a block on a new row with the
group gap even in the flat layout (the carried-bag slots still flow as one grid); `ns.Layout.ColumnsFor`
accounts for the block's extra rows and gap; `ns.Legend` adds a text-only "Keyring" row when the
client has a keyring. No new saved setting, button, event, API call or file.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none (no third-party libraries; WoW Forever 1.60.1, Interface 16001)

**Storage**: N/A - no SavedVariables change (`BaggerDB` schema stays at version 2)

**Testing**: busted (`tests/unit/layout_spec.lua`, `legend_spec.lua`, `inventory_spec.lua`), luacheck;
in-game checklist for the visual result

**Target Platform**: WoW Forever client 1.60.1 (build 71542 now; ruRU and enUS)

**Project Type**: single project (WoW addon; repository root is the addon folder)

**Performance Goals**: no extra scans or events; layout stays one pass per refresh (Principle IV)

**Constraints**: combat-safe (re-layout deferred as in 001 FR-014a), no new APIs, no `OnUpdate`

**Scale/Scope**: keyring is 8 slots on this client (API maximum 32); changes touch 4 Lua files, 2
locale files and their specs

## Constitution Check

*GATE: passes before research and again after design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS - no new API. The keyring is still reached only through `ns.Compat.KeyringBag()` / `GetNumSlots` (001 FR-021). |
| II. Combat-safe, taint-free | PASS - the block is a pure layout change inside the existing `Refresh` path, deferred while `InCombatLockdown()`; no new hooks or frame moves. |
| III. Non-destructive | PASS - no item action is added; keys stay on the secure item button template. |
| IV. Lightweight performance | PASS - one extra pass over at most 32 slots inside the existing grouping; no new events, caches or frames. |
| V. Simplicity | PASS - no new setting, button, file or library; reuses `groupGap`. Only Lua globals unchanged. |

Post-design re-check (after Phase 1): unchanged, all PASS. Complexity Tracking: no violations.

## Project Structure

### Documentation (this feature)

```text
specs/002-keyring-separate-section/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── layout-and-legend.md   # amendments to 001 contracts/modules.md and ui-window.md
├── checklists/requirements.md
└── tasks.md                   # /speckit-tasks
```

### Source Code (repository root)

```text
Inventory.lua            # tag keyring slot records (rec.keyring)
Logic/Layout.lua         # Group: KEYRING block section; Compute/ColumnsFor: block always on its own row
UI/Legend.lua            # Rows(categories, hasKeyring): text-only Keyring row; frame shows/hides it
UI/Frame.lua             # (read-only check) layoutAll already iterates sections in order; no change expected
Locale/enUS.lua         # KEYRING_SECTION
Locale/ruRU.lua         # KEYRING_SECTION
tests/unit/layout_spec.lua, legend_spec.lua, inventory_spec.lua
```

**Structure Decision**: keep the 001 structure; logic stays in `Logic/Layout.lua` (pure, tested),
UI files only consume it.

## Complexity Tracking

No principle violations. One workflow-gate deviation, recorded as the constitution requires:

| Deviation | Why | Simpler alternative rejected because |
|-----------|-----|--------------------------------------|
| The in-game checklist has no "interrupted sort" row | Bagger has no sorting (out of scope since 001); there is nothing to interrupt | A placeholder row would always be "skipped" and verify nothing |

## Notes on 001 documents

001 quickstart rows 33-34 and 001 FR-014/FR-019 describe keys flowing inside Miscellaneous and empty
keyring slots inside the Empty area. This feature supersedes those layout details. 002 tasks include
(T012) updating the 001 quickstart rows (9, 33-34) and adding pointer notes in 001 `spec.md` (FR-014,
FR-019), `data-model.md` and `contracts/modules.md`.
