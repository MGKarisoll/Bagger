# Implementation Plan: Bag Hover Highlight

**Branch**: `007-bag-hover-highlight` | **Date**: 2026-12-23 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/007-bag-hover-highlight/spec.md`

## Summary

While the Bagger window is open, pointing at one of the game's bag bar buttons (backpack, bag
slots, reagent bag slot, keyring) makes every slot of that bag glow in the window, filled and
empty, wherever the slot is shown. The glow follows refreshes, ends when the mouse leaves or the
window closes, and appears at once when the window opens under a resting mouse.

Technical approach (research R1-R5): a pure `ns.BagHover` lists the bag bar buttons by their
global names with bag IDs computed from `NUM_BAG_SLOTS` / `NUM_REAGENTBAG_SLOTS` (keyring through
`ns.Compat.KeyringBag()`), and holds a small hover tracker. A new `UI/BagBar.lua` looks the
buttons up at login, skipping any that are missing, adds `OnEnter`/`OnLeave`/`OnHide` handlers
with `HookScript`, and hooks `BaggerFrame`'s `OnShow` (nothing when the window itself is under the
mouse, since it covers any bag button there; otherwise a scan with `IsVisible()` + `IsMouseOver()`)
and `OnHide`. The glow is one Bagger-owned additive texture per pooled item button (OVERLAY 7, inset
2 px, periwinkle 0.45/0.45/1.0 at alpha 0.5), switched by `ns.ItemButtons.SetGlowBag(bag)` and
re-applied in `ItemButtons.Update`, so every existing refresh path (layout, combat refresh, sort,
release) keeps it on exactly the hovered bag's slots. Textures only: safe in combat. No new event,
setting, string, saved value or global.

## Technical Context

**Language/Version**: Lua 5.1 (WoW-embedded)

**Primary Dependencies**: none (no third-party libraries); WoW Forever 1.60.1, build 71542,
`## Interface: 16001`, ruRU (enUS identical)

**Storage**: N/A - no SavedVariables change (`BaggerDB` schema unchanged, FR-019)

**Testing**: busted (new `tests/unit/baghover_spec.lua` and `tests/unit/bagbar_spec.lua`, extended
`tests/unit/itembuttons_spec.lua`, `tests/unit/core_spec.lua` updated for the new login step;
all other specs unchanged as the regression check), luacheck; client gates `quickstart.md` §3
(G1, G1b, G2, G2c, G2b before implementation; all answered 2026-12-23) and in-game checklist §4

**Target Platform**: WoW Forever client 1.60.1 (ruRU and enUS)

**Project Type**: single project (WoW addon; repository root is the addon folder)

**Performance Goals**: per hover at most 2 x 36 texture show/hide; per window open one
`IsMouseOver()` on the window and at most one scan of 7 buttons; no `OnUpdate`, timer or new event; memory bounded by one texture per pooled button
(Principle IV, FR-018, SC-003)

**Constraints**: combat-safe (texture show/hide only, no change to secure frames or the bag bar
buttons); `HookScript` only, no `SetScript` on Blizzard frames; bags identified by numeric IDs,
never by text (FR-020); tolerate missing buttons (FR-021)

**Scale/Scope**: up to 7 hover sources (backpack, 4 bag slots, 1 reagent bag slot, keyring); 2 new
Lua files (`Logic/BagHover.lua`, `UI/BagBar.lua`), 2 changed (`UI/ItemButtons.lua`, `Core.lua`),
the `.toc`, `README.md`, `CHANGELOG.md`; tests: 2 new specs, `itembuttons_spec.lua` and
`core_spec.lua` changed

Unknowns: none left as NEEDS CLARIFICATION in the design. The client facts that cannot be read
offline - the bag bar buttons' global names and IDs, that `IsMouseOver()` and `HookScript`
behave on them, and whether `IsMouseOver()` reports a button covered by another frame - are gates
G1, G1b, G2, G2c and G2b in quickstart §3, answered **before
implementation** (research R1-R3, § Gate results, 2026-12-23). G2c showed that a button covered by
the Bagger window does report `IsMouseOver()`; the approved fix is in research R3 and the risk
below. `IsMouseOver()` itself, the bag IDs (0-5, keyring -1), the
unprotected window and texture changes on the secure item buttons in combat are already verified
by 001-006.

## Constitution Check

*GATE: passes before research and again after design.*

| Principle | Result |
|-----------|--------|
| I. Client API fidelity | PASS - new client dependencies: the bag bar buttons' global names (verified by gates G1/G1b on 2026-12-23; a missing name is skipped, FR-021/FR-022), `Frame:HookScript` (used since 001), `Frame:IsMouseOver` (verified 005 G2b; on the bag buttons inside `BaggerFrame`'s `OnShow` by G2/G2c; on `BaggerFrame` itself inside its own `OnShow` not yet verified, checklist row 30, and called in `pcall` with "not over the window" as the fallback), `Frame:IsVisible`, `Texture:SetBlendMode` (called only when present). No Retail-only API (`C_Container`, `GetMouseFocus`/`GetMouseFoci`) is used. Nothing here needs a new `ns.Compat` entry: the only uncertain items are frame names, resolved by a nil-safe lookup in `UI/BagBar.lua`, and the keyring through the existing `ns.Compat.KeyringBag()`. |
| II. Combat-safe, taint-free | PASS - `HookScript` on the bag bar buttons and `BaggerFrame` adds handlers without replacing Blizzard's; nothing is shown, hidden, moved or re-scripted on the bag bar or on the secure item buttons; the hover only shows/hides a Bagger-owned texture, the same operation as the existing dim overlay and brackets (verified in combat). No protected call. Item buttons stay `ContainerFrameItemButtonTemplate`. |
| III. Non-destructive | PASS - visual only (FR-017); no item action, no change to bag button clicks or drag-and-drop (FR-016). Sort untouched. |
| IV. Lightweight performance | PASS - event-driven (`OnEnter`/`OnLeave`/`OnShow`/`OnHide`); no polling; bounded work per hover and per open; at most one texture per pooled button, no caches. |
| V. Simplicity & self-containment | PASS - no setting, string, button, slash command, library or global (FR-019). Two new files: the pure one is required by the quality gate (testable decisions), the UI one keeps bag bar handling out of `UI/Frame.lua`. One look, one tracker; no per-bag colours, no animation (YAGNI). |

Post-design re-check (after Phase 1): unchanged, all PASS. Complexity Tracking: no violations.

## Project Structure

### Documentation (this feature)

```text
specs/007-bag-hover-highlight/
├── spec.md
├── plan.md              # this file
├── research.md          # Phase 0
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1 (gates §3, in-game checklist §4)
├── contracts/
│   └── bag-hover.md
├── checklists/
│   └── requirements.md
└── tasks.md             # Phase 2 (/speckit-tasks, not created here)
```

### Source Code (repository root)

```text
Bagger.toc               # + Logic/BagHover.lua after Logic/Hooks.lua; + UI/BagBar.lua after UI/Money.lua
README.md                # describe the bag hover highlight
CHANGELOG.md             # entry for this feature
Core.lua                 # login step "BagBar.Install" after "UI.InstallHooks"
Logic/
└── BagHover.lua         # NEW: Sources, BagOf, NewTracker, KEYRING, GLOW (pure)
UI/
├── BagBar.lua           # NEW: find bag bar buttons, HookScript enter/leave, window show/hide, scan on open
└── ItemButtons.lua      # glow texture; SetGlowBag; Update and Clear apply it
tests/unit/
├── baghover_spec.lua    # NEW
├── bagbar_spec.lua      # NEW (mocked frames)
├── core_spec.lua        # login step order gains "BagBar.Install"
└── itembuttons_spec.lua # glow cases
```

Unchanged: `Compat.lua`, `Inventory.lua`, `Sorter.lua`, `Logic/Layout.lua`, `Logic/Sort.lua`,
`Logic/Hooks.lua`, `UI/Frame.lua`, `UI/Legend.lua`, `UI/Skin.lua`, `Locale/*`, `Logic/DB.lua`,
`.luacheckrc` (no new globals or read globals).

**Structure Decision**: Single addon project as in 001-006: pure logic in `Logic/` with busted
specs, WoW-facing code in `UI/`, login wiring in `Core.lua`.

## Implementation notes for /speckit-tasks

- Order: gates G1/G1b/G2/G2c/G2b (player; record in research § Gate results, adjust the name table if
  needed) → `Logic/BagHover.lua` + `baghover_spec.lua` + toc → glow in `UI/ItemButtons.lua` +
  `itembuttons_spec.lua` → `UI/BagBar.lua` + `bagbar_spec.lua` + toc → `Core.lua` login step →
  README / CHANGELOG → in-game checklist §4.
- US1 (ordinary bags) is delivered by the whole chain; US2 (specialty bags, keyring) needs no extra
  code beyond the reagent and keyring sources, because the glow is keyed by bag ID and already
  reaches block slots; US3 is the tracker rules (closed window, close, open under the mouse) plus
  the glow in `Update`/`Clear` and the combat rows of the checklist.
- The `## Version:` bump in `Bagger.toc` belongs to the release, not to this feature's tasks.

## Risks

- **Bag bar names differ on this client** (R1): mitigated by gates G1/G1b before implementation;
  a missing button is skipped without error.
- **No keyring button on this client** (001 R14 only names the `B` key): then the keyring is not a
  hover source (FR-022) and US2's keyring scenario is N/A.
- **A hovered bag bar button hidden while the mouse is on it** (bag bar collapse, if the client has
  one) might not fire `OnLeave`: the source buttons' `OnHide` is hooked as a leave too (contract
  § `ns.BagBar`); checklist row 29 confirms it.
- **Bag button covered by another frame when the window opens** (e.g. the Bagger window dragged
  over the bag bar): `IsVisible()` + `IsMouseOver()` test the button's rectangle, not mouse focus.
  Gate G2c (2026-12-23) confirmed that a button covered by the Bagger window is reported, so a
  plain scan on open would start a glow the mouse never entered and that no `OnLeave` would end
  (FR-007, SC-004). Fix (approved by the user, research R3): `underMouse()` asks
  `window:IsMouseOver()` first and returns nil without scanning when it is true; an error or a
  missing method counts as "not over the window" and the scan runs. Not yet verified in game:
  `BaggerFrame:IsMouseOver()` inside its own `OnShow` (checklist row 30). Accepted limitation: a bag
  button covered by another addon's frame can still glow by mistake until the window closes or the
  mouse enters and leaves a bag button; no verified focus API (`GetMouseFocus`, `GetMouseFoci`)
  exists on this client.
- **Glow look**: one constant table (`ns.BagHover.GLOW`); rows 13-15 give the player's verdict.

## Complexity Tracking

No constitution violations; nothing to justify.
