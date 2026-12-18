# Research: Keyring as a Separate Section

No NEEDS CLARIFICATION items remain. Decisions below; "verified" means checked against the 001
code in this repository, "in game" means it goes on the checklist.

## R1 - Where the keyring is recognised

- **Decision**: `ns.Inventory.ScanBag` sets `rec.keyring = (bag == ns.Compat.KeyringBag())` on every
  BagSlot (next to `specialty`). `ns.Layout.Group` reads only `slot.keyring`.
- **Rationale**: `Logic/` must stay free of WoW API/Compat calls (CLAUDE.md, constitution workflow),
  and the keyring bag ID is only known through Compat (001 FR-021). A boolean on the record keeps
  Layout pure and testable.
- **Alternatives**: pass the keyring bag ID into `Group` as an argument (rejected: extra signature
  change for every caller and test); infer from `bag < 0` (rejected: hard-codes an ID, violates FR-021).

## R2 - Section model

- **Decision**: `Group` returns, after the EMPTY section, a final section
  `{ key = "KEYRING", slots = ..., visible = true, block = true }`. Slot order inside it: occupied
  slots (keys) in bag order, then empty keyring slots. Keyring slots never enter category sections or
  EMPTY (FR-004). A pinned item sitting in the keyring still goes to PINNED and is not repeated in the
  block (spec edge case).
- **Rationale**: keeps `positions[i]` indexing (concatenation of section slots in order) unchanged for
  `UI/Frame.lua:layoutAll`, so the UI needs no change.
- **Alternatives**: a second return value with the block separate (rejected: breaks the single
  index space `layoutAll` relies on); tagging a category (rejected: keys are not a category, spec
  Assumptions).

## R3 - Layout of the block in the flat mode

- **Decision**: `Compute` treats a section with `block == true` like a separate-groups section in both
  modes: the running flat run is closed (last row finished), `groupGap` is added, the block starts at
  column 1 of a new row with its own wrap. The block adds no gap when it is the first visible
  content. Other sections keep their mode behaviour. Width = max(carried grid columns used,
  block columns used).
- **Rationale**: FR-001/002/005; reuses `groupGap` (no new setting, FR-011).
- **Alternatives**: draw a divider (rejected by clarification 2026-12-19); pad the block to a full row
  (rejected: spec edge case says no padding).

## R4 - Column count and height budget

- **Decision**: `ColumnsFor(totalSlots, separateGroups, blockSlots)` gets an optional third argument
  (default 0). The worst case adds one more group and `ceil(blockSlots / columns)` rows; the
  carried part uses `totalSlots - blockSlots`. `Compute` passes the block size automatically.
- **Rationale**: SC/001 FR-014a: a full inventory plus an 8-32 slot keyring must still fit
  `maxHeight` or be scaled; omitting it would push the window past the screen.
- **Alternatives**: ignore the block in the estimate and rely on the scale fallback (rejected:
  shrinks the window needlessly).

## R5 - Legend entry

- **Decision**: `Legend.Rows(categories, hasKeyring)` appends `{ key = "KEYRING",
  labelKey = "KEYRING_SECTION" }` with no `color` when `hasKeyring`. The frame code draws no swatch
  for it (text label aligned with the other labels) and shows/hides the row on each `Toggle` using
  `ns.Compat.KeyringBag() ~= nil`, resizing the panel.
- **Rationale**: clarification 2026-12-19 (text-only entry, only when the keyring has slots, FR-009).
- **Alternatives**: grey swatch (rejected: implies a colour for keys); build the row once at panel
  creation (rejected: legend is built lazily, so a keyring that appears later would be missed).

## R6 - Text

- **Decision**: new key `KEYRING_SECTION`: enUS "Keyring", ruRU "Связка ключей" (the name the client
  itself uses for the keyring window, verified from the 001 diagnostics).
- **Rationale**: 001 rule that user-facing strings go through `ns.L`.

## R7 - Combat and events

- **Decision**: no new event. Key add/remove already marks the keyring dirty via `BAG_UPDATE` and
  re-lays out on `BAG_UPDATE_DELAYED`; combat deferral is the existing `layoutPending` path.
- **Rationale**: FR-010. The 001 audit (R14-event) accepted partial coverage of stand-alone keyring
  events; this feature inherits that limit and does not widen it.

## R8 - In-game items

- The visual result (row, gap, dimming, legend row text in ruRU) cannot be run here; it goes on the
  quickstart checklist. No new API needs verification.

## Checklist results

In-game checks `quickstart.md` §3 K1-K12 (the keyring block, its gap, the legend row, combat
behaviour, scaling and `/reload` without Lua errors):

- Result: **K1-K12 all passed**, no failures.
- Client: WoW Forever (ruRU), run on 2026-12-19.
- Verified by the user.
