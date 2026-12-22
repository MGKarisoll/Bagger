# Implementation Plan: Specialty Bags as Separate Sections

**Branch**: `006-separate-specialty-bags` | **Date**: 2026-12-22 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/006-separate-specialty-bags/spec.md`

## Summary

Show every carried specialty bag (the reagent bag, and quiver, soul, herb and other family bags) as
its own block in the combined window: all of that bag's slots, items in slot order then empty
slots, on a new row with the keyring's gap, after the ordinary bags' slots and before the keyring,
in bag order, identical in both display modes. Each block gets a text-only legend entry naming the
bag's kind in the client language.

Technical approach (research R1-R5): `ns.Inventory` tags each specialty-bag slot with a `bagKind`
derived by a new pure `ns.BagKinds` from numbers the scan already reads (the reagent-bag test by
bag ID, else the bag's family bit mask; unknown gives `GENERIC`). `ns.Layout.Group` pulls
specialty-bag slots out of the category and `EMPTY` sections into one `SPECIALTY_BAG` section per
bag marked `block = true`, between `EMPTY` and `KEYRING`, reusing the 002 block placement;
`ns.Layout.ColumnsFor` learns to size for several blocks. `ns.Legend` gains pooled text-only rows,
fed by `UI/Frame.lua` from the sections of each layout pass. No new client API, event, setting,
button or SavedVariables change; sort, footer and dimming untouched.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none (no third-party libraries); WoW Forever 1.60.1, build 71542,
`## Interface: 16001`, ruRU (enUS identical)

**Storage**: N/A - no SavedVariables change (`BaggerDB` schema unchanged, FR-017)

**Testing**: busted (`tests/unit/layout_spec.lua`, `legend_spec.lua`, `inventory_spec.lua`, new
`bagkinds_spec.lua`; `sort_spec.lua` / `sorter_spec.lua` unchanged as the regression check),
luacheck; in-game checklist `quickstart.md` §4 and gates §3

**Target Platform**: WoW Forever client 1.60.1 (ruRU and enUS)

**Project Type**: single project (WoW addon; repository root is the addon folder)

**Performance Goals**: no extra scan, event or API call; grouping stays one pass per refresh; at
most `ns.Compat.MaxBag()` pooled legend font strings (Principle IV)

**Constraints**: combat-safe (re-layout and legend update deferred together, 001 FR-014a); no
`OnUpdate`; kinds by numeric family bits / bag ID only, never by localized text (FR-009a, FR-018)

**Scale/Scope**: up to 5 carried bags (bag 5 is the reagent bag on this client); touches 1 new and
4 existing Lua files (`Logic/Layout.lua`, `Inventory.lua`, `UI/Frame.lua`, `UI/Legend.lua`), 2
locale files, the `.toc`, `README.md`, `CHANGELOG.md` and 4 spec files

Unknowns: none left as NEEDS CLARIFICATION. The client facts that cannot be read offline (which
bag kinds exist and their family bits) are gates G1-G3 in quickstart §3; the design works without
them (unconfirmed kinds show "Specialty bag") and they only fix the rows of the kind table
(FR-009b).

## Constitution Check

*GATE: passes before research and again after design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS - no new API call. The kind uses `rec.family` (`ns.Compat.GetBagFamily`, verified 001 R13) and `rec.reagentBag` (`ns.Compat.IsReagentBag`, verified 003 S4). Which kinds the client has and their bits are uncertain, so they are in-game gates G1-G3 and FR-009b keeps the feature open until the player confirms them. |
| II. Combat-safe, taint-free | PASS - blocks are produced inside the existing `Refresh` → `layoutAll` path, deferred while `InCombatLockdown()`. The legend is a plain non-secure frame and only changes text inside that same path. No new hooks; item buttons stay secure templates. |
| III. Non-destructive | PASS - no item action is added; the sort is not touched (FR-015). |
| IV. Lightweight performance | PASS - one pass over the slots as today; no new events, caches or per-event tables beyond the section list already built; legend rows pooled and bounded by the bag count. |
| V. Simplicity & self-containment | PASS - no setting, button, library or global. One new pure file (`Logic/BagKinds.lua`) is justified: the kind table must be unit-tested without the WoW API (constitution quality gate) and is shared by Inventory and Legend. |

Post-design re-check (after Phase 1): unchanged, all PASS. Complexity Tracking: no violations.

## Project Structure

### Documentation (this feature)

```text
specs/006-separate-specialty-bags/
├── spec.md
├── plan.md              # this file
├── research.md          # Phase 0
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1 (gates §3, in-game checklist §4)
├── contracts/
│   └── specialty-blocks.md
├── checklists/
│   └── requirements.md
└── tasks.md             # Phase 2 (/speckit-tasks, not created here)
```

### Source Code (repository root)

```text
Bagger.toc               # + Logic/BagKinds.lua after Logic/Classifier.lua
README.md                # describe the specialty-bag blocks and their legend entries
CHANGELOG.md             # entry for this feature
Logic/
├── BagKinds.lua         # NEW: kind table, KindOf, LabelKey (pure)
└── Layout.lua           # Group: SPECIALTY_BAG blocks; BlockKinds; ColumnsFor list form; Compute passes block sizes
Inventory.lua            # ScanBag sets rec.bagKind
UI/
├── Frame.lua            # layoutAll feeds ns.Legend:SetBagKinds(...)
└── Legend.lua           # Rows(categories, hasKeyring, bagKinds); pooled text rows; SetBagKinds
Locale/
├── enUS.lua             # BAG_KIND_* keys
└── ruRU.lua             # BAG_KIND_* keys
tests/unit/
├── bagkinds_spec.lua    # NEW
├── layout_spec.lua      # new block cases; 003 FR-007d / 001 specialty-EMPTY cases rewritten (research R8)
├── legend_spec.lua      # bag-kind rows
└── inventory_spec.lua   # rec.bagKind
```

Unchanged: `Compat.lua`, `Logic/Sort.lua`, `Sorter.lua`, `UI/ItemButtons.lua`, `Logic/DB.lua`,
`Core.lua`, `.luacheckrc` (no new globals).

**Structure Decision**: Single addon project as in 001-005: pure logic in `Logic/` with busted
specs, WoW-facing code in `Inventory.lua` and `UI/`, strings in `Locale/`.

## Implementation notes for /speckit-tasks

- Order: `BagKinds` (+ spec, toc, locale keys) → `Inventory.bagKind` → `Layout.Group` /
  `BlockKinds` / `ColumnsFor` / `Compute` (+ specs; rewrite obsolete cases) → `Legend` → `Frame`
  wiring → gates G1-G3 → trim/extend the kind table and locale keys → in-game checklist §4.
- US1 (reagent bag) is fully delivered by the layout change plus `REAGENT`; US2 needs no extra code
  beyond the family bits; US3 is the legend work plus the regression checks.
- `README.md` and `CHANGELOG.md` get this feature's description and entry; the `## Version:` bump
  in `Bagger.toc` belongs to the release.

## Complexity Tracking

No constitution violations; nothing to justify.
