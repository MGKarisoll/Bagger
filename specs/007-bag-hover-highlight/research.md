# Research: Bag Hover Highlight

Spec: [spec.md](./spec.md). Contracts: [contracts/bag-hover.md](./contracts/bag-hover.md). Data
shapes: [data-model.md](./data-model.md). Validation: [quickstart.md](./quickstart.md).

Every statement about the client below is marked **VERIFIED** (with the earlier spec that recorded
it) or **UNVERIFIED** (gate in quickstart §3). Nothing unverified is relied on without a fallback
that keeps the addon loading and the rest of the feature working.

## What the code does today

- **Item buttons are bound per slot.** `UI/ItemButtons.lua` binds one pooled
  `ContainerFrameItemButtonTemplate` button to each `(bag, slot)` (`Acquire`), keeps it in
  `bound[bag][slot]` until that slot disappears (`Release`), and redraws it through
  `ItemButtons.Update(button, rec)`. The button's bag never changes while it is bound; a sort moves
  items between buttons, not buttons between slots.
- **Every redraw goes through `Update`.** `UI:Refresh` calls it for every placed slot in
  `layoutAll` (out of combat), and for every slot that has a button in combat (layout deferred,
  `UI.layoutPending`, 001 FR-014a). `UI:RefreshButtons` (lock, cooldown, item info) calls it too.
  `Release` calls `ItemButtons.Clear`.
- **Bagger already draws plain textures on these secure buttons, in combat too**: background
  (BACKGROUND), plain border (BORDER), own icon (ARTWORK 7, inset 2 px), quality mark (OVERLAY 4,
  2 px edge lines or tinted art), category brackets (OVERLAY 5, 2 px corner arms), specialty dim
  (OVERLAY 6, black 55 %), count (OVERLAY 7). Textures are created lazily inside `Update`, which
  also runs in combat (005, 006 checklists PASS in combat).
- **The window** is `BaggerFrame`, not protected (001 R6, verified in game); its `OnShow` and
  `OnHide` are already extended with `HookScript` (money update, sort stop).
- **Blizzard hooks** use `hooksecurefunc` on globals and `HookScript` on the default
  `ContainerFrameN` frames (001 R5, R14). No Blizzard script is replaced anywhere.
- **Bag IDs**: backpack 0, carried bags 1..`NUM_BAG_SLOTS` (4), reagent bag slot 5
  (`NUM_REAGENTBAG_SLOTS` 1), keyring `-1` via `ns.Compat.KeyringBag()` - all **VERIFIED** (001
  "carried-bag range includes the reagent bag slot", 001 R14, 003 S4).
- **Mouse focus**: this client has **no `GetMouseFocus`**; `IsMouseOver()` on a frame works -
  **VERIFIED** (005 research, gate G2b: the slot line printed `IsMouseOver()`).
- **The bag bar itself** has never been inspected. Its button names, whether a keyring button
  exists (001 R14-window only names the `B` key route) and whether the buttons are protected are
  **UNVERIFIED**.

## R1 - Finding the bag bar buttons and their bag IDs (FR-001, FR-012, FR-020, FR-021, FR-022)

- **Decision**: a fixed, ordered table of global button names, each paired with a bag ID derived
  from numbers only, built by the pure `ns.BagHover.Sources(numBagSlots, numReagentSlots)`:

  | Source | Global name (UNVERIFIED, gate G1) | Bag |
  |--------|-----------------------------------|-----|
  | Backpack | `MainMenuBarBackpackButton` | 0 |
  | Bag slot i (i = 1..`NUM_BAG_SLOTS`) | `CharacterBag<i-1>Slot` | i |
  | Reagent bag slot j (j = 1..`NUM_REAGENTBAG_SLOTS`, none when nil) | `CharacterReagentBag<j-1>Slot` | `NUM_BAG_SLOTS + j` |
  | Keyring | `KeyRingButton` | `ns.Compat.KeyringBag()` at the time of the hover (`BagHover.KEYRING` marker) |

  At login `UI/BagBar.lua` looks each name up in `_G`; a name that is not a frame with
  `HookScript` and `IsMouseOver` is skipped silently (FR-021, FR-022). The keyring source gives no
  bag when `KeyringBag()` is nil.
- **Rationale**: these are the names the default UI has used for these buttons for many versions
  (Classic: backpack, `CharacterBagNSlot`, `KeyRingButton`; Mainline adds
  `CharacterReagentBag0Slot`), and this client mixes both lines (Mainline-style container template
  and a reagent bag slot, plus a classic keyring). The name encodes the bag index, so the mapping
  is plain arithmetic on `NUM_BAG_SLOTS` / `NUM_REAGENTBAG_SLOTS`, the same numbers
  `ns.Compat.MaxBag()` uses. No localized text is read (FR-020).
- **Gate**: G1 prints, for each name, whether it exists, is visible, its `GetID()`, its
  `GetBagID()` if it has one, and `IsProtected()`; G1b lists every global whose name looks like a
  bag bar button, to catch a name this table misses. If the names differ, the table in
  `Logic/BagHover.lua` is corrected **before** implementation; if the IDs printed by G1 contradict
  the arithmetic, the mapping is corrected the same way.
- **Alternatives considered**:
  - *Ask each button for its bag (`button:GetBagID()` / `GetID()`)*: rejected as the primary
    source. On Classic the bag slot buttons' `GetID()` is the inventory slot (20..23), not the bag;
    on Mainline `GetBagID` exists on the mixin. Which applies here is unknown, and a wrong answer
    would glow the wrong bag silently. G1 prints both so the table can be cross-checked once.
  - *Walk all children of a bag bar container (`MicroButtonAndBagsBar`, `BagsBar`)*: the container
    name differs between builds and is also unverified; it adds a second unknown for no gain.
  - *Scan `_G` at login for matching names*: unbounded work at login and relies on name patterns
    anyway; done once by hand in G1b instead.

## R2 - Observing enter and leave without taint (FR-001, FR-007, FR-008, FR-015, FR-016, FR-018)

- **Decision**: `button:HookScript("OnEnter", ...)` and `button:HookScript("OnLeave", ...)` on
  each found source button, once, at login (new login step after `UI.InstallHooks`), plus
  `HookScript("OnHide", ...)` treated as a leave, so a button hidden under the mouse (a bag bar
  collapse, if the client has one) cannot leave a glow behind whether or not the client fires
  `OnLeave` then. The hook
  handlers only update the hover tracker (R3) and toggle glow textures on Bagger's own item
  buttons; they never touch the bag bar button, the tooltip or any protected function.
- **Rationale**: `HookScript` adds a handler that runs after Blizzard's own and does not replace
  or wrap it, so the button's tooltip, highlight, click, drag and drop are unchanged (FR-016), and
  the original handler still runs securely. It is the same mechanism Bagger already uses on
  `ContainerFrameN` and on its own item buttons, and it is event-driven: nothing runs while the
  mouse is elsewhere (FR-018). `HookScript` creates the script slot when the button has no handler.
- **Alternatives considered**: `SetScript` (replaces Blizzard's handler: forbidden, Principle II);
  `hooksecurefunc` on a global such as `BagSlotButton_OnEnter` (the function name differs between
  Classic and Mainline and may be a mixin method on this client: another unknown, and it would also
  fire for bank bag buttons); polling the mouse in `OnUpdate` (Principle IV, FR-018); a transparent
  overlay frame over each button (would steal the mouse from the button, breaking FR-016).

## R3 - Hover state and "is the mouse on a bag button now?" (FR-008, FR-009, FR-010, FR-011)

- **Decision**: one pure tracker (`ns.BagHover.NewTracker()`) holds `shown` (the window is open)
  and `source` (the hovered source, or nil):
  - `Enter(source)`: ignored while the window is closed (FR-009); otherwise `source` becomes the
    hovered one (FR-008: entering another button simply replaces it).
  - `Leave(source)`: clears only when `source` is the hovered one, so an out-of-order leave of the
    previous button during a fast sweep never clears the new one (SC-004).
  - `Open(sourceUnderMouse)`: called from `BaggerFrame`'s `OnShow` hook with the result of
    `underMouse()`: nil at once when the window itself reports `IsMouseOver()` (it covers whatever
    bag button lies under the pointer, gate G2c); otherwise a scan of the found sources: the first
    one with `IsVisible()` and `IsMouseOver()` both true, else nil (FR-011). This covers a click on
    the backpack button that opened the window, the `B` key with the mouse resting on a button, and
    a window opened by the game.
  - `Close()`: from `BaggerFrame`'s `OnHide` hook; clears both (FR-010).
  - `GlowBag(keyringBag)`: the bag to glow, or nil (window closed, nothing hovered, keyring source
    without a keyring).
- **Rationale**: the scan on open is the only way to answer FR-011, because no `OnEnter` fires
  when the window appears under a resting mouse (and after `/reload` none has fired at all).
  `IsMouseOver()` is **VERIFIED** on this client (005 G2b) and needs no `GetMouseFocus` (absent,
  005). `IsVisible()` is required because `IsMouseOver()` tests the rectangle and a hidden button
  could match it. The scan runs at most once per window open over at most 7 buttons. Keeping the tracker
  pure makes every transition testable with busted (constitution quality gate).
- **Gate**: G2 confirms that, with the mouse resting on each bag bar button and the chat line sent
  with Enter, exactly that button's `IsMouseOver()` is true; G2b confirms `OnEnter`/`OnLeave`
  hooks fire on these buttons, including for the click that opens the bags.
- **Covered button (gate G2c, decided 2026-12-23)**: `IsVisible()` + `IsMouseOver()` test the
  rectangle, not mouse focus. G2c showed that a bag button covered by the Bagger window still
  reports `IsMouseOver()` in the window's `OnShow` (Gate results), so a plain scan would start a
  glow the mouse never entered; no `OnLeave` would follow and the glow would stick (FR-007,
  SC-004). **Fix (approved by the user)**: `underMouse()` first asks the window itself. If
  `window:IsMouseOver()` is true it returns nil without scanning: the window covers whatever bag
  button lies there, so nothing glows. Otherwise it scans the found buttons as above. The window
  call is in `pcall` like the button calls; an error, or a window without an `IsMouseOver`
  function, counts as "not over the window", so the scan still runs and FR-011 still works. The
  `OnEnter`/`OnLeave` handling, the tracker and its API are unchanged; no new API, `OnUpdate`,
  timer or event.
  - Why the window's answer is usable in `OnShow`: `UI/Frame.lua`'s `Show` does no layout work and
    `Refresh` keeps the layout current even while the window is hidden, so the window's size and
    position are normally already set when `OnShow` runs; the window is mouse-enabled.
    **VERIFIED** by behaviour, 2026-12-23: checklist row 30 passed with the window's own
    `IsMouseOver()` read inside its `OnShow` (§ Checklist results).
  - **Accepted limitation (user informed)**: a bag button covered by *another* addon's frame when
    the window opens can still glow by mistake, until the window closes or the mouse enters and
    leaves a bag button. No verified mouse-focus API exists on this client to tell which frame is
    on top; no unverified one (`GetMouseFocus`, `GetMouseFoci`) is assumed to exist.
- **Alternatives considered**: remembering the last `OnEnter` while the window is closed and using
  it at open (wrong after `/reload` and after a leave that happened while closed; the scan is
  exact); `GetMouseFoci` (not known to exist here; 005 found no `GetMouseFocus`); for the covered
  button, checking every visible frame's strata and level against each bag button (unbounded work
  over unknown frames, and still a guess about mouse focus); polling the mouse after open to end a
  wrong glow (`OnUpdate`/timer, Principle IV, FR-018).

## R4 - Drawing the glow on pooled secure buttons (FR-002..FR-005, FR-014, FR-015)

- **Decision**: one Bagger-owned texture per item button, `button.baggerGlow`, created lazily the
  first time it must show, on the button's own `OVERLAY` layer, sub-level 7, anchored like
  Bagger's icon (inset 2 px). `UI/ItemButtons.lua` holds the current glow bag
  (`ItemButtons.glowBag`) and:
  - `ItemButtons.SetGlowBag(bag)`: no-op when unchanged; otherwise hides the glow on every button
    in `bound[old]` and shows it on every button in `bound[new]`.
  - `ItemButtons.Update(button, rec)`: also shows the glow when `rec.bag == glowBag`, hides it
    otherwise. Every refresh path already goes through `Update`, so after any refresh the glow is
    on exactly the slots that now belong to the hovered bag (FR-014): items added or removed,
    bags swapped, display mode toggled, sort steps, pinned items (FR-005: the pinned item's button
    is still the `(bag, slot)` button), specialty and keyring blocks (FR-003).
  - `ItemButtons.Clear(button)`: hides it, so a button returned to the pool never carries a glow.
- **Why it follows every case**: the glow is keyed by bag ID, and a bound button's bag is fixed.
  A bag slot with no bag has no slots, so nothing glows (FR-012); a removed bag's buttons are
  released (glow cleared); a new bag's buttons get the glow from `Update` when the layout places
  them. In combat the layout is deferred: slots that already have buttons keep or get the glow in
  `Update` via the combat path of `Refresh`; slots without a button yet are not displayed and get
  it when the deferred layout runs at `PLAYER_REGEN_ENABLED` (spec edge case, FR-014 second half).
- **Combat safety**: only a texture's `Show`/`Hide` (and once its creation and colour) - the same
  operations as the existing dim overlay and brackets, which are verified in combat (001/005/006
  checklists). No `SetPoint`, `Show`, `Hide`, `SetParent`, `SetID` or attribute change on the
  secure button itself; no button is acquired or released by the hover. The window is not shown,
  hidden or moved by the hover (FR-017).
- **Alternatives considered**: a separate overlay frame per slot (more frames, would need moving
  with the button: frame moves on secure buttons are blocked in combat); `LockHighlight` on the
  template's highlight (the standard mouse-over highlight, which FR-013 says must stay
  distinguishable, and it is a button state change); `ActionButton_ShowOverlayGlow` (an action
  button animation that may not exist here, animated, and it creates frames).

## R5 - The look of the glow (FR-013)

- **Decision**: a steady, solid wash over the icon area (inset 2 px, so the slot's border band,
  the quality mark and the category corner brackets, all within the outer 2 px, are never covered),
  colour **periwinkle `r=0.45, g=0.45, b=1.0`**, alpha **0.5**, blend mode **`ADD`**, OVERLAY
  sub-level 7. Values live in `ns.BagHover.GLOW` so the player's verdict changes one table.
- **Why distinguishable**:
  - *Shape*: quality and category marks are thin lines at the edge or corners; the glow is a fill
    of the middle. The standard mouse-over highlight is a white additive square (file 130718, 005
    G2b) on the one slot under the mouse; the glow is coloured, appears on many slots at once and
    never while the mouse is on a slot (the mouse is on the bag bar).
  - *Colour*: blue-violet sits between the rare (blue) and epic (purple) quality hues and away from
    every category colour (yellow, dark red, teal, pink, tan, slate). Being additive it lightens
    whatever is under it, so the icon, count (OVERLAY 7, light text stays readable), cooldown swipe
    (its own frame, above the button's layers) and the locked desaturation remain visible.
  - *Dimmed empty specialty slots*: the dim is OVERLAY 6, the glow OVERLAY 7 above it, so it is
    not darkened by the dim and is clearly visible; the dim itself is untouched and shows unchanged
    when the glow goes.
- **Alternatives considered**: an outline inside the edge (would cover the plain quality lines,
  breaking FR-013); an outline outside the slot (draws over neighbouring slots of other bags,
  breaking FR-004); the client's `bags-glow-*` atlases (resemble the new-item flash that Bagger
  suppresses on purpose, and need art gates); a pulsing animation (spec assumes a steady glow;
  extra animation objects for no stated need).
- **Player judgement**: checklist rows 13-15. If the player finds it too weak or too close to a
  quality colour, only `ns.BagHover.GLOW` changes (e.g. alpha 0.65, or a warm white
  `1.0, 0.95, 0.75`).

## R6 - Combat, taint and Blizzard frames (FR-015, FR-016, Principle II)

- Hooks: `HookScript` only (R2), installed once. Allowed on protected frames too, and it does not
  change who owns the original handler. Whether the bag bar buttons are protected is printed by G1
  for the record; the design does not depend on it.
- The bag bar buttons are never shown, hidden, moved, re-parented or re-scripted by Bagger.
- Nothing in the hover path calls a protected function; `InCombatLockdown()` is not needed in the
  hover path because it only changes textures. `/reload` during combat: the login step installs
  the hooks in combat too, which `HookScript` allows.
- Checklist rows 16-18 and 23 cover combat and taint (blocked-action message, item use, bag button
  clicks).

## R7 - What is pure logic (constitution quality gate)

`Logic/BagHover.lua` (`ns.BagHover`, no WoW API): `Sources`, `BagOf`, `NewTracker` with its
transitions, and the `GLOW` style table. busted spec `tests/unit/baghover_spec.lua`. The WoW-facing
parts are thin: `UI/BagBar.lua` (find buttons, install hooks, window show/hide hooks, scan on open)
and the glow texture in `UI/ItemButtons.lua`; both get mock-based specs like the existing
`itembuttons_spec.lua` and `legend_spec.lua` (new `tests/unit/bagbar_spec.lua`, extended
`tests/unit/itembuttons_spec.lua`). `tests/unit/core_spec.lua` follows the new login step.

## R8 - Performance (FR-018, SC-003, Principle IV)

- Enter/leave: one `SetGlowBag` call, at most 2 x 36 texture `Show`/`Hide` (one bag off, one on).
- Window open: one `IsMouseOver()` call on the window, then (only when the mouse is not on the
  window) one scan of at most 7 buttons. Window close: one `SetGlowBag(nil)`.
- `Update`: one comparison and one `Show`/`Hide` per slot per refresh.
- Memory: at most one texture per pooled button (bounded by the pool), one tracker, one source list
  of at most 7 entries built at login. No caches, no per-event tables, no `OnUpdate`, no timers.

## Open questions for the player (gates G1, G1b, G2, G2c, G2b block implementation; see quickstart §3)

1. Which bag bar buttons does the client have, and under which global names (G1, G1b)?
2. Does `IsMouseOver()` report the button under a resting mouse, and do `OnEnter`/`OnLeave` hooks
   fire on these buttons, also for the click that opens the bags (G2, G2b)?
3. Does `IsMouseOver()` also report a bag button that another frame covers (G2c, R3)? Answered
   2026-12-23: yes (Gate results); R3 handles it.
4. Is there a keyring button at all? If not, the keyring is simply not a hover source (FR-022) and
   User Story 2's keyring scenario is recorded as "not applicable on this client".

## Gate results

Run by the player on 2026-12-23 (T001). Another addon (Auctioneer) was loaded during at least the
last test.

**G1 - PASS.** All seven candidate names exist, are visible buttons and are not protected:

| Name | `GetID()` | `GetBagID()` | `IsProtected()` |
|------|-----------|--------------|-----------------|
| `MainMenuBarBackpackButton` | 0 | 0 | false false |
| `CharacterBag0Slot` | 31 | 1 | false false |
| `CharacterBag1Slot` | 32 | 2 | false false |
| `CharacterBag2Slot` | 33 | 3 | false false |
| `CharacterBag3Slot` | 34 | 4 | false false |
| `CharacterReagentBag0Slot` | 35 | 5 | false false |
| `KeyRingButton` | -1 | -31 | false false |

The carried-bag numbers match the R1 arithmetic. `KeyRingButton:GetBagID()` is not the keyring's bag
(-1, 001 R14); the design does not use it and resolves the keyring through `ns.Compat.KeyringBag()`.
The client has a keyring button, so US2 acceptance scenario 3 applies. The R1 table is unchanged.

**G1b - PASS.** No bag slot button under another name. One extra button, `GamepadBackpackButton`
(presumably the controller layout's backpack button; its visibility was not checked), is not a
hover source.

**G2 - PASS for the backpack button.** Tested in the form T006 uses: `IsMouseOver()` read from a
`BaggerFrame` `OnShow` hook. With the mouse on the backpack button the hook reported
`MainMenuBarBackpackButton` and no other name. Opened with the `B` key
and the mouse elsewhere, it reported no button.
Not tested on the other buttons.

**G2c - the covered button IS reported.** On 2026-12-23 the player dragged the Bagger window over
a bag button, closed it, hooked `BaggerFrame`'s `OnShow` to print each bag bar button whose
`IsMouseOver()` is true, rested the mouse on that (covered) button and opened the window with `B`
on top of it. Output (14:26:13): `open over CharacterBag0Slot`, then `opened`. So `IsMouseOver()`
reports a button covered by the Bagger window, and a plain scan on open would start a glow that
sticks. Fix approved by the user the same day: `underMouse()` asks the window's own
`IsMouseOver()` first (R3). `BaggerFrame:IsMouseOver()` inside its own `OnShow` was not read in
this test; checklist row 30 verifies it. T006 goes ahead with the fix.

**G2b - PASS.** `OnEnter` and `OnLeave` hooks fired on all seven buttons, one leave before the next
enter, also in a fast sweep in both directions. (A first run printed every line twice, most likely
because the hook command had been run twice.) The player confirmed that the buttons'
tooltips and clicks stayed as usual.

## Offline check results

Run on 2026-12-23 (T009, quickstart §1) at `f751cae`, compared with the start commit `5e847d4`
(release 0.2.3). Nothing here was verified in game; that is T010 (quickstart §4).

| Check | Result |
|---|---|
| `luacheck .` | PASS: 0 warnings, 0 errors in 46 files |
| `busted` | PASS: 759 successes, 0 failures, 0 errors, 0 pending |
| `git diff 5e847d4 HEAD -- tests/unit` | PASS: only `baghover_spec.lua` and `bagbar_spec.lua` (new), `itembuttons_spec.lua` and `core_spec.lua` (changed) |
| Diff of `Compat.lua`, `Inventory.lua`, `Sorter.lua`, `Logic/{Layout,Sort,Hooks,DB}.lua`, `UI/{Frame,Legend,Skin}.lua`, `Locale/`, `.luacheckrc` | PASS: empty |
| `git diff 5e847d4 HEAD -- Bagger.toc` | PASS: two added lines (`Logic/BagHover.lua`, `UI/BagBar.lua`); `## Version:` unchanged |
| No new global, event, `OnUpdate`, timer, `SetScript`, setting, string or SavedVariables field (FR-018, FR-019) | PASS: read the diff of the `.lua` files outside `tests/` (`Core.lua`, `Logic/BagHover.lua`, `UI/BagBar.lua`, `UI/ItemButtons.lua`). Blizzard frames and the window get `HookScript` only; `_G` is only read; the new state is on `ns` modules, locals and `button.baggerGlow` |
| `Logic/BagHover.lua` references no WoW API | PASS: it calls only Lua's `type` and `setmetatable`; bag bar frame names appear as strings, slot counts arrive as arguments |

## Checklist results

Run by the player on 2026-12-23 (T010, quickstart §4) with the build at `ba111d5`, on the WoW
Forever client. The player reported the checklist as a whole: "all test cases are okay".

- **Rows 1-30: PASS**, as reported. No row was reported as failed or as N/A. The player gave no
  notes per row, so it is not known whether any row that depends on equipment or client options (10:
  two specialty bags of one kind, 29: hiding the bag bar) could not be run.
- **Look (rows 13-15)**: accepted; no change of colour or strength was asked for, so
  `ns.BagHover.GLOW` stays as designed (R5).
- **Covered button (row 30)**: PASS, so the window check of R3 works in game.
- **Bag bar buttons (FR-022)**: the seven of gate G1 (backpack, four bag slots, reagent bag slot,
  keyring).
- **enUS (FR-020)**: no enUS run was reported. The code reads no localized text.
