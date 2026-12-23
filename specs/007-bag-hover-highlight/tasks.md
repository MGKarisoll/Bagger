---

description: "Task list for 007-bag-hover-highlight"
---

# Tasks: Bag Hover Highlight

**Input**: Design documents from `/specs/007-bag-hover-highlight/`

**Prerequisites**: plan.md, spec.md, research.md (R1-R8), data-model.md, contracts/bag-hover.md, quickstart.md (gates G1, G1b, G2, G2c, G2b; checklist rows 1-30)

**Tests**: Included. The constitution requires `busted` unit tests for pure logic (`Logic/*`) and an
in-game checklist (quickstart.md §4) for everything that needs the client. Every code task changes
its spec in the same task, test first, so that `luacheck .` and `busted` are green at the end of
each task: every task is one branch and one PR (CLAUDE.md § Task tracking) and must be mergeable
on its own. A new `.lua` file is listed in `Bagger.toc` in the task that creates it.

**Organization**: Grouped by user story, in priority order (US1 P1, US2 P2, US3 P3). Paths are
relative to the repository root (the addon folder). No setup phase: the project, tooling and test
harness exist from feature 001. Run `luacheck .` and `busted` after every Lua change (CLAUDE.md).
No new setting, saved value, locale string, slash command, global or `.luacheckrc` entry in any
task (FR-019, plan.md § Constitution Check V).

**The gate blocks implementation** (plan.md § Technical Context, research R1-R3): T001 is run by
the player in game, and **T002 and T004 must not start until T001 is recorded**. T002 builds the
button-name table from G1/G1b; T004 relies on the hover detection that G2/G2b confirm. T003 and
every later task depend on T002 or T004 and so wait for the gate as well. If G2 or G2b shows that
`IsMouseOver()` or the `OnEnter`/`OnLeave` hooks do not behave as research R2/R3 assume, stop
after T001 and report it: the design has to be revised (`/speckit-plan`) before any code task.
Gate G2c (a bag button covered by the Bagger window) concerns only the scan on open. It was run on
2026-12-23 and the covered button **is** reported as under the mouse; the plan was revised the same
day (research R3: `underMouse()` asks the window's own `IsMouseOver()` first) and **T006**
implements that fix. It never blocked T002-T005.

**Terms**: a "source" is a HoverSource (`specs/007-bag-hover-highlight/data-model.md` § HoverSource);
the "tracker" is the HoverTracker (§ HoverTracker); "the glow" is `button.baggerGlow` (§ Glow).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: US1, US2 or US3 (spec.md)

---

## Phase 1: Client Gate (in game, needs the player) - G1/G1b/G2/G2b BLOCK T002 and T004; G2c shapes T006

**Purpose**: Confirm which bag bar buttons this client has, under which global names and bag IDs,
that hover detection works on them, and whether a button covered by the Bagger window still
reports `IsMouseOver()` (FR-011, FR-022, research R1-R3).

- [X] T001 Gates G1, G1b, G2, G2c, G2b (needs the player): ask the player to run, out of combat, the setup line and then G1, G1b, G2, G2c and G2b of `specs/007-bag-hover-highlight/quickstart.md` §3, in that order (G2c between G2 and G2b, G2b last, then `/reload`), and to paste the printed lines (order matters for G2b) and say whether the bag buttons' tooltips, clicks and highlights looked as usual. Record them with the date in `specs/007-bag-hover-highlight/research.md` § "Gate results": per candidate name whether it exists, is visible, its `GetID()`, `GetBagID()` and `IsProtected()` (G1); any bag-bar-like global the table misses (G1b); which name `IsMouseOver()` reported for each rested button and for empty space (G2); whether the G2 command, run with the Bagger window covering a bag button and the mouse resting on the covered button, reports that button (G2c: if it does, the scan on open would leave a stuck glow, so stop before T006 and report it for a plan revision; T002-T005 are not blocked); the enter/leave lines, including the fast sweep and the click that opens the bags (G2b); and whether the client has a keyring button (if not, US2 acceptance scenario 3 and checklist row 11 are recorded as N/A, FR-022). If a name differs or `GetBagID()` contradicts the arithmetic, correct the R1 table in `research.md` and the name list in the `Sources` comment of `specs/007-bag-hover-highlight/contracts/bag-hover.md` and the expected `Sources` result in `quickstart.md` §1 in this task, so that T002 builds the confirmed table. If G2 or G2b fails, stop and report it (see the note above). No Lua change. Done 2026-12-23: G1, G1b, G2 (backpack), G2b pass; G2c reported the covered button, handled by the plan revision in research R3 and implemented in T006

**Checkpoint**: research.md § "Gate results" holds the confirmed bag bar buttons and IDs, hover detection is confirmed, and the G2c result (covered button reported) is recorded with the approved fix in research R3, which T006 implements. Code tasks may start.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure hover model that every story uses: the list of sources, bag resolution, the
single hover tracker and the glow style.

- [X] T002 Create `Logic/BagHover.lua` (pure, no WoW API; `ns.BagHover`) per `specs/007-bag-hover-highlight/contracts/bag-hover.md` § `ns.BagHover` and research R1, R3, R5, using the names confirmed in T001: `KEYRING` (a unique marker value), `GLOW` (the GlowStyle constant of `specs/007-bag-hover-highlight/data-model.md` § GlowStyle: GlowStyle.r/g/b, GlowStyle.a, GlowStyle.blend, GlowStyle.inset, GlowStyle.sublevel), `Sources(numBagSlots, numReagentSlots)` returning HoverSource entries in bar order (data-model.md § HoverSource: HoverSource.name, HoverSource.bag; a non-number `numBagSlots` behaves as 4, nil/0/non-number `numReagentSlots` gives no reagent source, the keyring source is always listed), `BagOf(source, keyringBag)` and `NewTracker()` with `Open`, `Close`, `Enter`, `Leave`, `GlowBag` following data-model.md § HoverTracker (HoverTracker.shown, HoverTracker.source, the invariant and the state-transition table). Bags are numbers only, never text (FR-020); malformed input returns nil and never errors (`.claude/rules/pure-logic-and-tests.md`). In `Bagger.toc` add `Logic/BagHover.lua` after `Logic/Hooks.lua`. First create `tests/unit/baghover_spec.lua` (loaded through `tests/helpers/load.lua`) with the `BagHover` cases of `specs/007-bag-hover-highlight/quickstart.md` §1: `Sources(4, 1)` gives the full ordered table; `(4, nil)` and `(4, 0)` give no reagent source; a non-number `numBagSlots` behaves as 4; `BagOf` for carried, keyring (with and without `keyringBag`), nil and malformed sources; the tracker transitions (closed `Enter` ignored, `Open(nil)` then `Enter(a)` glows a, `Enter(b)` replaces a, late `Leave(a)` keeps b, `Leave(b)` clears, `Open(a)` glows a at once, `Close()` clears and a following `Enter` is ignored, keyring source with nil `keyringBag` glows nothing, `source == nil` whenever `shown == false`); `GLOW` has every field of GlowStyle and its colour differs from every `ns.Categories` colour (load `Logic/Categories.lua` into the spec's `ns`). Nothing calls the module yet (FR-001, FR-006, FR-007, FR-008, FR-009, FR-010, FR-011, FR-020). Depends on T001

**Checkpoint**: `luacheck .` and `busted` pass; the game behaves exactly as before.

---

## Phase 3: User Story 1 - Pointing at a bag shows which slots are its own (Priority: P1) MVP

**Goal**: With the window open, hovering the backpack or a bag slot button glows every slot of that
bag, filled and empty, wherever it is shown; the glow follows the mouse from button to button and
ends when the mouse leaves (FR-001 to FR-005, FR-007, FR-008, FR-012, FR-013, FR-016, FR-017,
FR-020, FR-021, SC-001 to SC-003).

**Independent Test**: With the window open and at least two ordinary bags carried, point at one
bag's button and count the glowing slots (= bag size, no other bag's slot glows); move away and
the glow is gone (quickstart §4 rows 4-8, 12-15).

### Implementation for User Story 1

- [X] T003 [US1] Add the glow to `UI/ItemButtons.lua` per `specs/007-bag-hover-highlight/contracts/bag-hover.md` § `ns.ItemButtons` and research R4, R5: module field `ItemButtons.glowBag` and `ItemButtons.SetGlowBag(bagOrNil)` (no-op when unchanged; hides the glow on every button in `bound[old]`, shows it on every button in `bound[new]`, then stores the new bag); `ItemButtons.Update(button, rec)` also shows the glow when `rec.bag == ItemButtons.glowBag` and hides it otherwise; `ItemButtons.Clear(button)` also hides it. The texture `button.baggerGlow` follows `specs/007-bag-hover-highlight/data-model.md` § Glow (Glow.`button.baggerGlow`: created lazily on first need with `CreateTexture(nil, "OVERLAY", nil, GLOW.sublevel)`, inset `GLOW.inset` on all sides, colour through the module's `solid` helper, `SetBlendMode(GLOW.blend)` only when the texture has it; style read from `ns.BagHover.GLOW`, data-model.md § GlowStyle) and is the only thing these paths add: no `Show`/`Hide`/`SetPoint`/`SetParent`/`SetID` on the button itself, no `Acquire`/`Release`, nothing else on the button changes (FR-004, FR-013, FR-015, FR-017). A button without `CreateTexture` (test doubles) gets no glow and no error. First extend `tests/unit/itembuttons_spec.lua` (its `ns` now also loads `Logic/BagHover.lua`; add `SetBlendMode` to the texture stub where needed) with the `ItemButtons` cases of `specs/007-bag-hover-highlight/quickstart.md` §1: `SetGlowBag` shows the glow on all bound buttons of the new bag, filled and empty, hides it on the old bag's, touches no other bag's button and is a no-op when unchanged; `SetGlowBag` for a bag with no bound button shows nothing (FR-012); `Update` shows it for `rec.bag == glowBag` and hides it otherwise, so a redraw after a refresh puts it on exactly the hovered bag's slots (FR-014); `Clear` hides it; the texture is created once per button, on OVERLAY sub-level 7, only when first needed (no texture while `glowBag` is nil); the quality mark, brackets, count, icon and specialty dim overlay are unchanged by the glow; the button's own `Show`/`Hide`/`SetPoint` are never called by these paths; nothing breaks for a button without `CreateTexture`. Nothing calls `SetGlowBag` yet (FR-002, FR-003, FR-004, FR-005, FR-013, FR-014). Depends on T002
- [X] T004 [US1] Create `UI/BagBar.lua` (`ns.BagBar`) per `specs/007-bag-hover-highlight/contracts/bag-hover.md` § `ns.BagBar` steps 1-3 and research R2, R6, and wire it at login per § `Core.lua`: `Install()` runs once (flag); builds `ns.BagHover.Sources(NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS)`, looks each name up in `_G` and keeps it in `ns.BagBar.found` (`{ source, button }`, data-model.md § HoverSource "At runtime") only when it is a table with `HookScript` and `IsMouseOver` functions (FR-021, FR-022); on each kept button `HookScript("OnEnter")` -> `tracker:Enter(source)`, `HookScript("OnLeave")` and `HookScript("OnHide")` -> `tracker:Leave(source)`, each `HookScript` call in `pcall` (a failure drops that source only); on `ns.UI.BuildFrame()` `HookScript("OnShow")` -> `tracker:Open(nil)` and `HookScript("OnHide")` -> `tracker:Close()`; after every transition `apply` = `ns.ItemButtons.SetGlowBag(tracker:GlowBag(ns.Compat.KeyringBag()))`. The scan for a button already under the mouse when the window opens (contract `underMouse()`) is T006 (US3). Never `SetScript` on a Blizzard frame, never show/hide/move a bag bar button, never touch `GameTooltip`, no `OnUpdate`, timer or new event (FR-015, FR-016, FR-017, FR-018). In `Bagger.toc` add `UI/BagBar.lua` after `UI/Money.lua` (before `Core.lua`). In `Core.lua` add the login step `{ "BagBar.Install", function() ns.BagBar.Install() end }` right after `UI.InstallHooks`, and document it in the ordered-steps comment above `loginSteps` (`Core.lua` L14-L28), after the `InstallHooks` line: `BagBar.Install` bag bar hover hooks and window show/hide hooks, after `InstallHooks` because the frame must exist. First create `tests/unit/bagbar_spec.lua` (mocked frames recording `HookScript` handlers; `_G` names set and restored around each case; `ns` with `Logic/BagHover.lua`, a fake `ns.ItemButtons.SetGlowBag` recording its argument, `ns.Compat.KeyringBag` and a fake `ns.UI.BuildFrame`) with the `BagBar.Install` cases of `specs/007-bag-hover-highlight/quickstart.md` §1 that belong here: missing globals, non-table globals and frames without `HookScript`/`IsMouseOver` are skipped without error; a `HookScript` that errors drops only that source; hooks are installed once (second `Install` adds nothing); entering a source while the window is hidden calls nothing or `SetGlowBag(nil)` only; window shown then enter backpack -> `SetGlowBag(0)`, enter bag slot 2 -> `SetGlowBag(2)` (FR-008), leave -> `SetGlowBag(nil)` (FR-007); a late leave of the previous button keeps the current bag; a source button's `OnHide` acts as its leave; the window's `OnHide` clears the glow (FR-010); `SetScript` is never called on any mock. Update `tests/unit/core_spec.lua`: add `BagBar = { Install = fake("BagBarInstall") }` to its `ns` and `"BagBarInstall"` after `"InstallHooks"` in "runs the steps in order"; the printed-line counts of the other cases stay as they are. Depends on T002, T003

**Checkpoint**: US1 is complete: with the window open, hovering the backpack or a bag slot button glows that bag's slots; quickstart §4 rows 4-8 and 12-15 can be tried in game. Opening the window with the mouse already on a button does not glow yet (US3, T006).

---

## Phase 4: User Story 2 - Specialty bags and the keyring light up their blocks (Priority: P2)

**Goal**: The reagent bag slot, any bag slot holding a specialty bag and the keyring button glow
exactly their own block's slots (a pinned item of that bag in its pinned position); the keyring
button does nothing without a keyring block (FR-003, FR-005, FR-006, FR-022).

**Independent Test**: With a reagent bag (or another specialty bag) and a keyring, open the window
and hover the specialty bag's button, then the keyring button: each time exactly the matching
block's slots glow (quickstart §4 rows 9-11).

### Implementation for User Story 2

- [X] T005 [US2] Cover the specialty-bag and keyring sources end to end (plan.md § Implementation notes: no new production code expected; the glow is keyed by bag ID). In `tests/unit/bagbar_spec.lua` add: with `NUM_REAGENTBAG_SLOTS = 1` and the reagent button present, entering it gives `SetGlowBag(5)`; with `NUM_REAGENTBAG_SLOTS` nil the reagent name is not looked up; entering the keyring button gives `SetGlowBag(-1)` when `ns.Compat.KeyringBag()` returns -1 and `SetGlowBag(nil)` when it returns nil (FR-006), resolved at hover time (KeyringBag changing between two hovers is followed); a missing `KeyRingButton` leaves the other sources working (FR-022). In `tests/unit/itembuttons_spec.lua` add: buttons bound to the reagent bag (5) and the keyring (-1) glow on `SetGlowBag` of their bag, including an empty specialty slot whose dim overlay stays shown under the glow (glow sub-level above the dim, research R5) and returns unchanged when the glow ends; two specialty bags of the same kind (e.g. bags 4 and 5) - only the hovered one's buttons glow (US2 acceptance 4); a pinned record of the hovered bag (`rec.bag` of that bag, placed in `PINNED`) glows on `Update` (FR-005). If a case fails, fix it in `UI/BagBar.lua` or `UI/ItemButtons.lua` in this task, within `specs/007-bag-hover-highlight/contracts/bag-hover.md`. Depends on T004

**Checkpoint**: US1 and US2 are complete: every bag bar button with a bag behind it glows its bag's slots; quickstart §4 rows 9-11 can be tried in game.

---

## Phase 5: User Story 3 - The highlight never gets in the way (Priority: P3)

**Goal**: The glow exists only while the window is open, appears at once when the window opens
under a resting mouse (Clarifications 2026-12-23), never stays behind, follows refreshes, and is
combat-safe (FR-009, FR-010, FR-011, FR-014, FR-015, FR-018, SC-004 to SC-007). FR-009, FR-010
and FR-014 are already implemented by T002-T004 (tracker, window `OnHide`, glow in
`Update`/`Clear`); this phase adds FR-011.

**Independent Test**: Rest the mouse on a bag button and open the window with `B`, and click the
backpack button to open it: that bag glows at once; close while hovering and reopen away from the
bar: nothing glows (quickstart §4 rows 18-20).

### Implementation for User Story 3

- [X] T006 [US3] Glow at once when the window opens under a resting mouse (FR-011, research R3), per `specs/007-bag-hover-highlight/contracts/bag-hover.md` § `ns.BagBar` step 3 (`Open(underMouse())`) and `underMouse()`: in `UI/BagBar.lua` the window's `OnShow` hook calls `tracker:Open(underMouse())`, where `underMouse()` first asks the window (the frame from `ns.UI.BuildFrame()`): if `window:IsMouseOver()` is true it returns nil without scanning any button, because the window covers whatever bag button lies under the pointer (gate G2c showed that a covered button still reports `IsMouseOver()`, research R3 and § "Gate results"); otherwise it returns the source of the first `ns.BagBar.found` entry whose `button:IsVisible()` and `button:IsMouseOver()` are both true, else nil. Every call is in `pcall` and an error counts as false; a window `IsMouseOver` that errors, or a window without an `IsMouseOver` function, counts as "not over the window", so the scan still runs (FR-011). The `OnEnter`/`OnLeave`/`OnHide` handling, the tracker and its API stay unchanged. No `OnUpdate`, timer or event: per open one window call and at most one scan of 7 buttons (FR-018, research R8). First add to `tests/unit/bagbar_spec.lua` (the fake window from `ns.UI.BuildFrame` gets a settable `IsMouseOver`) the remaining cases of `specs/007-bag-hover-highlight/quickstart.md` §1 § `BagBar.Install`: with the window not under the mouse, `OnShow` picks the first source that is visible and under the mouse (`SetGlowBag` of its bag at once, without any `OnEnter`); a hidden source under the mouse is ignored; no source under the mouse gives `SetGlowBag(nil)`; an `IsMouseOver` on a button that errors is treated as false; with the mouse over the window and over a source button it covers (both `IsMouseOver` true) -> `SetGlowBag(nil)` and no button's `IsMouseOver` is called; with the mouse on a source button outside the window (window `IsMouseOver` false) -> that bag glows; a window `IsMouseOver` that errors, and a window without `IsMouseOver`, -> the scan still runs and the button under the mouse glows; close while hovering, then open with no source under the mouse -> nothing glows (FR-010, SC-004); a `B`-key open and a click on the backpack that opens the window are the same `OnShow` path (one case each, simulated by calling the hook with the mouse flag set). `BaggerFrame:IsMouseOver()` inside its own `OnShow` is not verified in game: checklist row 30 (T010) verifies it. Accepted limitation (research R3): a bag button covered by another addon's frame can still glow by mistake until the window closes or the mouse enters and leaves a bag button; do not add code for it. Depends on T001, T004

**Checkpoint**: All stories are implemented; quickstart §4 rows 1-3 and 16-30 can be tried in game (row 30: window over the bag bar, opened with `B` while the pointer is over a covered bag button; nothing glows, and moving the mouse away leaves nothing glowing; this also verifies `BaggerFrame:IsMouseOver()` inside its own `OnShow`).

---

## Phase 6: Polish & Cross-Cutting Concerns

- [X] T007 [P] Update `README.md`: in § Usage / § The window add a bullet that, while the window is open, pointing at a bag on the game's bag bar (backpack, bag slots, reagent bag slot, keyring) makes every slot of that bag glow in the window, filled and empty, wherever it is shown (category groups, pinned items, empty area, specialty-bag or keyring block); the glow ends when the mouse leaves or the window closes, and appears at once if the window opens with the mouse on a bag button; nothing happens with the window closed; there is no setting. In § Project layout add the bag hover to the `Logic/` and `UI/` lines. Name the bag bar buttons in general words (not global names). Depends on T006
- [X] T008 [P] Add an entry to `CHANGELOG.md` under `[Unreleased]` (no version bump; the `## Version:` bump in `Bagger.toc` belongs to the release, plan.md § Implementation notes): Added, pointing at a bag on the game's bag bar (backpack, bag slots, reagent bag slot, keyring) with the Bagger window open makes all that bag's slots glow in the window, filled and empty, wherever they are shown; the glow follows the mouse, ends when it leaves or the window closes, and appears at once when the window opens under the mouse. Visual only, no setting; layout, footer, legend, sort and bag buttons unchanged. Depends on T006
- [ ] T009 Final offline checks of `specs/007-bag-hover-highlight/quickstart.md` §1, recorded with the date in `specs/007-bag-hover-highlight/research.md` under a new section "Offline check results": `luacheck .` reports 0 warnings and 0 errors; `busted` passes. Compare with the fixed start commit `5e847d4` (release 0.2.3), not with `main`, because the per-task PRs may already be merged there: `git diff 5e847d4 HEAD -- tests/unit` touches only `tests/unit/baghover_spec.lua`, `tests/unit/bagbar_spec.lua` (new), `tests/unit/itembuttons_spec.lua` and `tests/unit/core_spec.lua`, every other pre-existing spec unchanged; `git diff 5e847d4 HEAD -- Compat.lua Inventory.lua Sorter.lua Logic/Layout.lua Logic/Sort.lua Logic/Hooks.lua Logic/DB.lua UI/Frame.lua UI/Legend.lua UI/Skin.lua Locale/ .luacheckrc` is empty (plan.md § Project Structure "Unchanged", FR-019); `git diff 5e847d4 HEAD -- Bagger.toc` shows only the two new file lines (no `## Version:` change); no new global, event, `OnUpdate`, timer, `SetScript` on a Blizzard frame, setting, string or SavedVariables field (FR-018, FR-019); `Logic/BagHover.lua` references no WoW API. Fix what fails in the file concerned. Depends on T005, T006, T007, T008
- [ ] T010 In-game verification (needs the player): ask the player to install the build and run rows 1-30 of `specs/007-bag-hover-highlight/quickstart.md` §4 on the WoW Forever client (ruRU; enUS if possible, FR-020), Bagger only (FR-021), and write each result (PASS / FAIL / N/A with notes) with the date to `specs/007-bag-hover-highlight/research.md` under a new section "Checklist results", including the player's verdict on the glow's look (rows 13-15) and the confirmed set of bag bar buttons (FR-022). Rows that cannot be run (no keyring button, no second specialty bag of one kind, no bag bar collapse) are recorded as N/A with the reason. A failed row, or a look the player wants changed (only `ns.BagHover.GLOW` in `Logic/BagHover.lua`), gets its own fix task before this one is closed. Depends on T001, T009

---

## Dependencies & Execution Order

### Phase Dependencies

- **Gate (Phase 1)**: T001 first; G1/G1b/G2/G2b **block T002 and T004** (and through them every later task); G2c (covered button reported, 2026-12-23) led to the window check in T006 (research R3).
- **Foundational (Phase 2)**: T002 after T001.
- **US1 (Phase 3)**: T003 after T002; T004 after T002 and T003 (it calls `SetGlowBag`) and T001.
- **US2 (Phase 4)**: T005 after T004.
- **US3 (Phase 5)**: T006 after T004 and T001 (done; G2c result recorded and the fix approved).
- **Polish (Phase 6)**: T007 and T008 after T006; T009 after T005-T008; T010 last.

### User Story Dependencies

- **US1 (P1)**: T002 (foundational), T003, T004.
- **US2 (P2)**: no code beyond US1 (the reagent and keyring sources are in T002, the glow is keyed by bag ID); T005 adds its coverage.
- **US3 (P3)**: the tracker rules (T002), the window hooks and glow in `Update`/`Clear` (T003, T004); T006 adds FR-011.

### Files edited by more than one task (one task at a time)

- `UI/BagBar.lua`, `tests/unit/bagbar_spec.lua`: T004, T005, T006
- `UI/ItemButtons.lua`, `tests/unit/itembuttons_spec.lua`: T003, T005
- `Bagger.toc`: T002, T004
- `specs/007-bag-hover-highlight/research.md`: T001, T009, T010

### Parallel Opportunities

- T005 [US2] and T006 [US3] both follow T004 but both edit `tests/unit/bagbar_spec.lua`, so they run one after the other.
- T007 and T008 in parallel (different files).

Because each task is its own branch and PR merged in order, the recommended execution is the
numeric order; the parallel pair above only says which tasks do not touch each other's files.

---

## Parallel Example: after T006

```text
Task: "T007 README.md: describe the bag hover highlight"
Task: "T008 CHANGELOG.md: [Unreleased] Added entry"
```

---

## Implementation Strategy

### MVP First (User Story 1)

1. T001: the player runs the gates; record them (code waits for this).
2. T002: pure hover model with the confirmed button table.
3. T003, T004: glow on item buttons, bag bar hooks and login wiring.
4. **Stop and validate**: quickstart §4 rows 4-8 and 12-15 in game if the player wants an early look.

### Incremental Delivery

1. US1 (T002-T004) -> hovering a bag button shows its slots.
2. US2 (T005) -> verified for the reagent bag, specialty bags and the keyring.
3. US3 (T006) -> glow at once when the window opens under the mouse.
4. Polish (T007-T010) -> docs, changelog, offline checks, in-game checklist.

---

## Notes

- Each task leaves `luacheck .` and `busted` green; the spec change and the code change it covers
  are in the same task.
- No release in this feature: the `CHANGELOG.md` entry goes under `[Unreleased]` and
  `## Version:` in `Bagger.toc` is not bumped.
- Tick tasks in this file and move their tickets on the Bagger board as they land (CLAUDE.md).
