# Quickstart: Validating the Inventory Frame Redesign

Contract: [contracts/ui-skin.md](./contracts/ui-skin.md). Shapes: [data-model.md](./data-model.md).
Decisions and gate results: [research.md](./research.md).

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

Game-name check: the frame helper and portrait names live in `Compat.lua` only.

```bash
grep -rnE "NineSliceUtil|NineSliceLayouts|SetPortraitToTexture|CreateMaskTexture" --include=*.lua --exclude-dir=specs --exclude-dir=tests --exclude-dir=.claude --exclude-dir=.specify .
```

Expected: matches in `./Compat.lua` only. The item-action greps of 001 and 003 quickstart §1 give
the same results as before.

Expected unit coverage:

- `Theme.PickTier`: `metal` only with all three capabilities true; `plain` for each one false,
  for nil and for a non-table.
- `Theme.WindowSize`, `Theme.GridOrigin`: grid size plus insets for both tiers; `minWidth`
  applies to the grid width; an unknown tier behaves as `plain`.
- `Theme.ClampInsets`: covers the overhang and the part of the corner icon outside the window.
- `Theme.TitleWidth`: positive at the minimum window width for both tiers (spec edge case
  "narrow window", SC-003).
- Footer fit: counter for `999/999` plus the money width fits the minimum width.
- `Theme` constants: every colour has four numbers in 0..1; the body is see-through; both tiers
  have every metric; each category colour of `ns.Categories` keeps the minimum contrast against
  the body colour (FR-013).
- `Theme.PickFont`: first existing candidate, nil when none exists.
- `Compat.HasNineSlice`, `Compat.ApplyNineSlice`, `Compat.SetPortrait` (with stubs): false / the
  last fallback without the game names; never an error; a failing helper returns false.
- `Legend.Rows`, `Layout`, `Money`, `Core` and every other existing spec: unchanged and green.
  `core_spec.lua` additionally expects the `skin:` debug line.

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload` (as in 001 quickstart §2).

## 3. Client art gates (run BEFORE implementing; paste the output back)

No gate blocks the feature: a failed gate selects the plain fallback. Run them in order, with the
game's map and quest log window open for comparison where a gate says "by eye".

| Gate | Command | What to report |
|------|---------|----------------|
| G1a | `/run local n=NineSliceUtil print(n and n.ApplyLayoutByName, NineSliceLayouts and NineSliceLayouts.PortraitFrameTemplate, NineSliceLayouts and NineSliceLayouts.ButtonFrameTemplateNoPortrait)` | The three printed values (`function`, `table`, `table` means present) |
| G1b | `/run for k,v in pairs(NineSliceLayouts.PortraitFrameTemplate) do local t=type(v)=="table" print(k, t and v.atlas, t and v.x, t and v.y) end` | All lines (piece name, atlas, offsets). Skip if G1a printed `nil` for the layout |
| G1c | `/run local g=C_Texture.GetAtlasInfo for _,a in ipairs({"UI-Frame-Metal-CornerTopLeft","UI-Frame-PortraitMetal-CornerTopLeft","_UI-Frame-Metal-EdgeTop","!UI-Frame-Metal-EdgeLeft"}) do print(a,g(a)~=nil) end` | The four lines. Only needed if G1b printed no atlas names |
| G2a | `/run BST=CreateFrame("Frame",nil,UIParent) local f=BST f:SetSize(300,200) f:SetPoint("CENTER") local t=f:CreateTexture() t:SetAllPoints() t:SetColorTexture(.04,.04,.05,.9) NineSliceUtil.ApplyLayoutByName(f,"PortraitFrameTemplate")` | A screenshot of the test frame beside the map and quest log window; any error text |
| G2b | `/run local f=BST for _,k in ipairs({"TopLeftCorner","TopRightCorner","BottomLeftCorner","BottomRightCorner"}) do local p=f[k] print(k,p and p:GetLeft()-f:GetLeft(),p and p:GetTop()-f:GetTop(),p and p:GetWidth(),p and p:GetHeight()) end` | The four lines (they give the insets and the overhang) |
| G3a | `/run print(SetPortraitToTexture, UIParent.CreateMaskTexture)` | The two values |
| G3b | `/run local t=BST:CreateTexture(nil,"OVERLAY") t:SetSize(58,58) t:SetPoint("TOPLEFT",-5,7) if SetPortraitToTexture then SetPortraitToTexture(t,"Interface\\Icons\\INV_Misc_Bag_08") else t:SetTexture("Interface\\Icons\\INV_Misc_Bag_08") end` | A screenshot: is the bag icon shown, is it round, does it sit in the ring |
| G2c | Enter combat (a training dummy), run G2a's command again, leave combat | Any "action blocked" message or error |
| G4a | Open the current Bagger window beside the map and quest log window | By eye: is Bagger's close button the same red and gold square as the reference's? A screenshot |
| G4b | `/run local g=C_Texture.GetAtlasInfo for _,a in ipairs({"RedButton-Exit","RedButton-exit-pressed","RedButton-Highlight"}) do print(a,g(a)~=nil) end` | The three lines. Only needed if G4a's answer is no |

Clean up with `/reload` (the test frame `BST` is a throwaway global of the gate, not of the addon).

`BST` and `_G` names in the commands are for the gate only; Bagger's code adds no global.

## 4. In-game checklist

Run with `/console scriptErrors 1` (or BugSack). Record the tier first: `/bagger debug` prints
`skin: metal` or `skin: plain`. Compare by eye with the map and quest log window open.

| # | Step | Expected | Spec |
|---|------|----------|------|
| V1 | `/reload`, then log out and in | No Lua error; `/bagger debug` shows the `skin:` line | FR-021 |
| V2 | Open the bags | Border on four sides, title bar with "Bagger", bag icon at the top-left corner, dark body | US1-1, FR-001 to FR-004 |
| V3 | Compare with the map and quest log window | Border, title bar, corner icon, close button and body read as the same family (5 parts) | US1-2, SC-001 |
| V4 | Look at the grid edges | Even margin left, right and bottom; no slot touches the border, title bar or footer | US1-3, FR-004 |
| V5 | Click the close button; reopen; press Escape | Closes both times | US1-4, FR-005 |
| V6 | Look at the title bar | Sort, groups, legend: same size, no border and no dark fill, in a row left of the close button | US2-1, FR-006 |
| V7 | Hover each button | Highlight and the same tooltip as before | US2-2, FR-007 |
| V8 | Click the groups button twice | Layout switches both ways; the on state is visibly different (highlight stays on) | US2-3 |
| V9 | Start a sort on shuffled bags | The sort button looks busy while it runs; a second click cancels | US2-4 |
| V10 | Look at the footer | Free/total as plain text (no border, no dark background) at the left, in line with the first item column, money at the right, both inside the border | US2-5, FR-008, FR-009 |
| V11 | Open the legend | Same border and body as the window; title gold, rows white; swatch colours as before; keyring row present when the keyring exists | US3, FR-011 |
| V12 | Move the window to each screen edge and corner, legend open | The corner icon and the close button stay on screen; the legend stays on screen and its border does not overlap the window's | FR-015, edge case |
| V13 | Drag the window by the title bar, by the body between slots, and by the corner icon | It moves each time; after `/reload` it is where it was left | US4-5, FR-015 |
| V14 | On a character whose position was saved before the update | The window opens at the saved place | US4-1, SC-007 |
| V15 | Backpack only (unequip the bags or use a fresh character) | Border, title bar and footer intact; title, buttons and icon do not overlap | Edge cases, SC-003 |
| V16 | Largest bags available plus the keyring | Same as V15; if the window is scaled down, border pieces stay joined at the corners | Edge cases, FR-016 |
| V17 | Carry more than 999 gold (or check the widest amount available) | Money and counter do not touch | Edge case |
| V18 | In combat: open, close, reopen; use a potion from the window; drag an item; shift-click a link | All work; no "action blocked", no error | US4-2, US4-3, FR-014, FR-021 |
| V19 | Loot during combat with the window open, then leave combat | Icons update in combat; the layout and window size update after combat; the border follows the new size | FR-016 |
| V20 | Compare items with a screenshot taken before the update (same bags) | Same order, columns, category brackets, dimmed specialty slots, keyring section | US4-4, FR-012, FR-013 |
| V21 | Look at each of the six category colours on the new body | Each is told apart at a glance | SC-006 |
| V22 | Vendor, bank, mailbox: open and close each | The window opens and closes with them as before | SC-002 |
| V23 | Play 30 minutes with combat; open and close the window 20 times or more | Zero errors, zero "action blocked" | SC-004 |
| V24 | Open the window repeatedly | No visible delay compared with before | SC-005 |
| V25 | Switch the client to enUS (if available) and repeat V2, V6, V11 | Same look; title and tooltips fit | FR-020 |
| V26 | Run the in-game checklists of 001, 002 and 003 (their quickstart §4) | Every row passes unchanged | SC-002 |

Not testable on demand in game: the `plain` tier on a client where the `metal` tier works (covered
by unit tests of `Theme.PickTier` and the `Compat` stubs; to see it, temporarily rename
`Theme.WINDOW_LAYOUT` to a name that does not exist and `/reload`, then put it back).
