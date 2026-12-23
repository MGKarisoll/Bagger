# Quickstart: Validating Bag Hover Highlight

Contracts: [contracts/bag-hover.md](./contracts/bag-hover.md). Data shapes:
[data-model.md](./data-model.md). Decisions: [research.md](./research.md).

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

Expected new or changed unit coverage (summary; `tasks.md` holds the full case list):

- `BagHover.Sources`: `(4, 1)` gives backpack 0, `CharacterBag0Slot`..`CharacterBag3Slot` 1..4,
  `CharacterReagentBag0Slot` 5, `KeyRingButton` `KEYRING`, in that order; `(4, nil)` and `(4, 0)`
  have no reagent source; a non-number `numBagSlots` behaves as 4.
- `BagHover.BagOf`: carried sources give their number; the keyring source gives `keyringBag`, nil
  when it is nil; nil and malformed sources give nil.
- `BagHover.NewTracker`: closed `Enter` does nothing; `Open(nil)` then `Enter(a)` glows a; `Enter(b)`
  replaces a; a late `Leave(a)` keeps b; `Leave(b)` clears; `Open(a)` glows a at once; `Close()`
  clears and a following `Enter` is ignored; keyring source with nil `keyringBag` glows nothing.
- `BagHover.GLOW`: colour differs from every `ns.Categories` colour.
- `ItemButtons`: `SetGlowBag` shows the glow on all bound buttons of the new bag and hides it on
  the old bag's, touches no other bag, is a no-op when unchanged; `Update` shows it for
  `rec.bag == glowBag` and hides it otherwise; `Clear` hides it; the glow texture is created once
  per button, on OVERLAY 7, only when first needed; nothing breaks for a button without
  `CreateTexture`; the button's own `Show`/`Hide`/`SetPoint` are never called by these paths.
- `BagBar.Install`: missing globals and frames without `HookScript`/`IsMouseOver` are skipped
  without error; hooks are installed once; `OnShow` picks the first source that is visible and
  under the mouse; a hidden source under the mouse is ignored; with the mouse over the window and
  over a source button it covers, `OnShow` gives `SetGlowBag(nil)` and scans no button; with the
  mouse on a source button outside the window (window `IsMouseOver` false), that bag glows; a
  window `IsMouseOver` that errors, or a window without `IsMouseOver`, still lets the scan run (the
  button under the mouse glows); the window's `OnHide` clears the
  glow; a source button's `OnHide` acts as its leave; enter while the window is hidden changes
  nothing.
- `Core`: the login step list has `BagBar.Install` right after `UI.InstallHooks`
  (`tests/unit/core_spec.lua`).
- All other existing specs pass unchanged (layout, legend, sort, sorter, inventory).

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload` (setup as in 001
quickstart §2). Have BugSack or `/console scriptErrors 1` on.

## 3. Client gates

### Before implementation (block the design; paste the output back)

Run out of combat. Each line is one chat command. Gates G1 and G1b decide the button table
(research R1); G2, G2c and G2b confirm the hover detection (research R2, R3). Run G2b last: its
test hooks stay until `/reload`.

**Setup** - stores the candidate names for the lines below (run once per session):

```text
/run BN={"MainMenuBarBackpackButton","CharacterBag0Slot","CharacterBag1Slot","CharacterBag2Slot","CharacterBag3Slot","CharacterReagentBag0Slot","KeyRingButton"}
```

**G1 - Which bag bar buttons exist.** Per name: type, visible, `GetID()`, `GetBagID()` (or `false`
when the button has none), protected - or `missing`. Expected: the first six exist and are visible;
`KeyRingButton` may be missing. Report every line.

```text
/run for _,n in ipairs(BN) do local b=_G[n] if b then local ok,id=pcall(function() return b:GetBagID() end) print(n,b:GetObjectType(),b:IsVisible(),b:GetID(),ok and id,b:IsProtected()) else print(n,"missing") end end
```

**G1b - Names the table may miss.** Lists globals whose names look like bag bar buttons. Report the
list (it may be long; a screenshot of the chat is fine). If it errors, report the error.

```text
/run for k,v in pairs(_G) do if type(k)=="string" and type(v)=="table" and (k:find("Bag%d+Slot$") or k:find("KeyRing") or k:find("Backpack")) then print(k) end end
```

**G2 - The button under a resting mouse.** Type the line in the chat, rest the mouse on the
backpack button and press Enter without moving the mouse. Repeat for each bag slot button, the
reagent bag slot button and the keyring button (if any), and once with the mouse in empty space.
Expected: exactly the hovered button's name, then `done`; only `done` in empty space.

```text
/run for _,n in ipairs(BN) do local b=_G[n] if b and b:IsVisible() and b:IsMouseOver() then print("under mouse:",n) end end print("done")
```

**G2c - A covered bag button. RESOLVED 2026-12-23** (research § Gate results). The player dragged
the Bagger window over a bag button, closed it, hooked `BaggerFrame`'s `OnShow` to print each bag
bar button whose `IsMouseOver()` is true, rested the mouse on the covered button and opened the
window with `B`. The hook printed `open over CharacterBag0Slot`: `IsMouseOver()` ignores covering
frames. The design was fixed before T006: `underMouse()` returns nil when the window itself is
under the mouse (research R3); checklist row 30 verifies it in game. The line below is the G2
form of the test, kept for reference; it need not be run again.

```text
/run for _,n in ipairs(BN) do local b=_G[n] if b and b:IsVisible() and b:IsMouseOver() then print("under mouse:",n) end end print("done")
```

**G2b - Enter and leave hooks fire.** Adds test hooks that print `enter <name>` / `leave <name>`.
Then: move the mouse over each bag bar button and off again; sweep fast across all of them; click
the backpack button once (the bags open) and move away. Report the printed lines (order matters),
and whether the buttons' tooltips, clicks and highlights looked as usual. `/reload` afterwards to
remove the test hooks.

```text
/run for _,n in ipairs(BN) do local b=_G[n] if b then b:HookScript("OnEnter",function() print("enter",n) end) b:HookScript("OnLeave",function() print("leave",n) end) end end
```

If a name is missing in G1 but G1b shows a matching button under another name, the name tables in
research R1, `contracts/bag-hover.md` (§ `ns.BagHover`, `Sources`) and §1 above are corrected
before implementation (`Logic/BagHover.lua` does not exist yet). If `GetBagID()` in G1 contradicts
the bag numbers of research R1, report it: the mapping is corrected the same way. G2c printed the
covered button; the agreed fix (research R3) is part of T006.

### Non-blocking

None. The glow's look (colour, alpha, blend) is judged in §4 rows 13-15.

## 4. In-game checklist (UNVERIFIED until run on the client)

Bagger only, other addons disabled (FR-021). Carry at least two ordinary bags, the reagent bag (or
another specialty bag) and, if possible, keys on the keyring. "Glows" means the wash of research
R5 on that slot. For each row record PASS / FAIL / N/A and notes.

| # | Case | Expected | Spec |
|---|------|----------|------|
| 1 | Login and `/reload`, window closed | No Lua error; nothing glows | constitution, FR-021 |
| 2 | `/reload` with the mouse resting on the backpack button, window closed | No error; nothing glows | edge case |
| 3 | Window closed: hover every bag bar button | Nothing from Bagger, no error | FR-009, SC-005 |
| 4 | Window open: hover the backpack button, then move away | Exactly the backpack's slots glow, filled and empty (count = backpack size); none after leaving, window as before | US1-1, US1-3, FR-002, FR-007, SC-001 |
| 5 | Hover each ordinary bag's button | Its items glow in their category groups and its empties in the empty area; count = bag size; no other slot glows | US1-2, FR-003, FR-004 |
| 6 | Move straight from one bag button to the next; then sweep fast across all and off the bar | Never two bags at once; glow follows the button; none after leaving the bar | US1-4, FR-008, SC-004 |
| 7 | Rows 4-5 with "separate groups" on and off | Same slots glow; only positions differ | US1-5 |
| 8 | Hover the bag holding the pinned item (Hearthstone) | The pinned slot glows in its pinned position | FR-005 |
| 9 | Hover the reagent bag slot button, and any other specialty bag's button | Every slot of that bag's block glows, dimmed empties included; nothing outside (pinned item excepted) | US2-1, US2-2 |
| 10 | Two specialty bags of the same kind (if available): hover one | Only that bag's block glows | US2-4 |
| 11 | Hover the keyring button (if the client has one); also with an empty keyring / no keyring block | Every keyring slot glows; nothing when no block is shown. No button: N/A, record it | US2-3, FR-006, FR-022 |
| 12 | Hover a bag slot button with no bag in it (right after hovering a bag) | Nothing glows; the earlier glow is gone | FR-012 |
| 13 | Look: glowing filled slot, ordinary empty slot, dimmed empty specialty slot | Clearly visible on all three; the dimming returns unchanged afterwards | FR-013 |
| 14 | Look: compare with green/blue/purple quality frames, category brackets and the mouse-over highlight of a slot | Glow is told apart at a glance from each; give your verdict on colour and strength | FR-013 |
| 15 | Under the glow: icon, stack count, quality mark, category brackets, a cooldown (use a potion or Hearthstone first), a locked slot (drag an item of the hovered bag onto its own bag button) | All stay visible and unchanged | FR-013 |
| 16 | In combat (training dummy or mob), window open: hover bag buttons and move away; then right-click an item in the window | Glow on/off as out of combat; item used; no "action blocked" message, no error | FR-015, SC-006 |
| 17 | In combat, with a bag button hovered, drag an item from another bag onto it | The item moves into that bag; its slot glows where it is shown now; after combat ends the layout updates and the glow still matches the bag | FR-014 (deferred layout) |
| 18 | In combat, rest the mouse on a bag button and open the window with `B` | That bag's slots glow at once | FR-011, FR-015 |
| 19 | Out of combat, window closed: click the backpack button (the window opens under the mouse); then close, rest the mouse on a bag slot button and press `B` | Glow at once both times, without moving the mouse | FR-011, US3-3 |
| 20 | While a bag glows, close the window with Escape or `B`; reopen with the mouse away from the bar | Glow gone on close; nothing glows on reopen | FR-010, US3-2 |
| 21 | While hovering a bag button, drop an item from another bag onto it | The drop works as before; after the refresh the item's new slot glows | US3-4, FR-014, FR-016 |
| 22 | Equip a different bag into a hovered bag slot (drag it onto the button), then remove the bag | After each refresh the glow matches the bag now in the slot; none when the slot is empty | FR-014, edge case |
| 23 | Bag buttons: left-click, right-click, drag a bag out and back, tooltip and own highlight, with the window open and closed | Exactly as without Bagger's highlight | FR-016, SC-007 |
| 24 | Start a sort, then hover a bag button while it runs | Glow stays on that bag's slots while items move; the sort finishes normally | FR-014, edge case |
| 25 | Interrupted sort: start a sort, hover a bag button, then close the window with `B` (or enter combat) | The sort stops with its usual message; no glow left on reopen; no error | constitution, FR-010 |
| 26 | Full inventory: hover every bag button | Counts as rows 4-11; no visible delay or stutter | SC-001, SC-003 |
| 27 | Bank, vendor and mailbox each open with the window: hover bag bar buttons, then the bank's bag buttons | Bag bar works as in rows 4-6; bank bag buttons make nothing glow | edge case |
| 28 | With no bag hovered, compare layout, footer, legend and a Sort result with the previous version | Identical | SC-007, FR-019 |
| 29 | If the client lets you hide or collapse the bag bar: do it while the window is open | No error; nothing stays glowing | edge case, FR-021 |
| 30 | Drag the window so it covers the bag bar, close it, rest the pointer where the window will cover a bag button and open it with `B` | Nothing glows; moving the mouse away (off the window and the bag bar) leaves nothing glowing. This also verifies `BaggerFrame:IsMouseOver()` inside its own `OnShow` (UNVERIFIED until this row passes). Another addon's frame covering a bag button is out of scope (accepted limitation, research R3) | FR-007, FR-011, SC-004 (research R3, G2c) |
