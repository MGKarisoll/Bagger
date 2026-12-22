# Quickstart: Validating the Item Slot Redesign

Contract: [contracts/item-slots.md](./contracts/item-slots.md). Shapes:
[data-model.md](./data-model.md). Decisions and gate results: [research.md](./research.md).

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

Game-name check:

```bash
grep -rnE "GetFileIDFromPath|ITEM_QUALITY_COLORS|GetAtlasInfo" --include=*.lua --exclude-dir=specs --exclude-dir=tests --exclude-dir=.claude --exclude-dir=.specify .
```

Expected: matches in `./Compat.lua` only. The item-action greps of 001 and 003 quickstart §1 give
the same results as before.

Expected unit coverage:

- `SlotLook.Choose`: first existing candidate per piece; `plain` when none exists; each piece falls
  back alone; `shared` only with a chosen `bordered` background.
- `SlotLook.Drop`: only the failed piece changes; a shared border is chosen again.
- `SlotLook.CANDIDATES`: the validation rules of data-model § Art record.
- `SlotLook.QualityColor`: nil for nil, text, 0 and 1; a colour from 2 up; the first source wins; the
  second is used when the first lacks the quality; nil for an unknown quality or malformed colour.
- `Compat.HasArt`, `SetArt`, `QualityColorSources` (with stubs): no error without the game names.
- `ItemButtons`: one background and one border per button, reused; no lines with art or a shared
  border; the mark at `OVERLAY` 4 is shown, recoloured, and hidden for common, empty and cleared
  slots; a template `IconBorder` is hidden; failing art drops that piece only.
- `Inventory.OnItemInfo`: redraws a re-read slot whose category did not change; no re-layout then.
- `Core`: the three debug lines.

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload` (as in 001 quickstart §2).

## 3. Client art gates (run BEFORE implementing; paste the output back)

No gate blocks the feature: without an answer the piece uses its plain version or today's
behaviour. Run them in order, out of combat. Each line is one chat command (under 255 characters).
Take one screenshot per G3 and G4 step. What each outcome decides: research § Open items.

`BSM`, `BST` and `BSS` are throwaway globals of the gates, not of the addon. `/reload` removes them,
so after a `/reload` run their lines again.

### G1 - Which art exists

**G1a**, atlases. Report the five lines (name, width, height; `nil` means missing).

```text
/run for _,a in ipairs({"bags-item-slot64","bags-glow-white","bags-glow-green","bags-glow-blue","bags-glow-purple"}) do local i=C_Texture.GetAtlasInfo(a) print(a,i and i.width,i and i.height) end
```

**G1b**, files. Report the three lines. `Bad\Nope` does not exist on purpose: what differs in its
line is how the addon can notice missing art.

```text
/run local t=UIParent:CreateTexture() for _,p in ipairs({"Buttons\\UI-Quickslot2","Common\\WhiteIconFrame","Bad\\Nope"}) do p="Interface\\"..p print(p,t:SetTexture(p),t:GetTexture(),GetFileIDFromPath and GetFileIDFromPath(p)) end
```

### G2 - What the client's own slots use

**G2a**, fields of the slot template. Report all lines; `IconBorder` matters most.

```text
/run local b=CreateFrame("Button",nil,UIParent,"ContainerFrameItemButtonTemplate") for k,v in pairs(b) do if type(v)=="table" and v.GetObjectType then print(k,v:GetObjectType(),v.GetTexture and (v:GetAtlas() or v:GetTexture())) end end
```

**G2b**, a slot of the client. Switch Bagger off in the AddOns list and `/reload`, so that the
client's own bags open. Run the first line once. Then type the second line in the chat, point the
mouse at a slot, and press Enter with the mouse still on it.

```text
/run BSM=function() local m=GetMouseFoci and GetMouseFoci()[1] or GetMouseFocus() print(m:GetName(),m:GetWidth()) return m end
```

```text
/run for _,r in ipairs({BSM():GetRegions()}) do if r:IsShown() and r.GetTexture then local l,s=r:GetDrawLayer() print(l,s,r:GetAtlas() or r:GetTexture(),floor(r:GetWidth()),floor(r:GetHeight()),r:GetAlpha(),r:GetVertexColor()) end end
```

Run the second line on each of these and report the lines with the slot's name:

1. an **empty** slot of the client's bag;
2. a slot with a **common** (white) item in the client's bag;
3. a slot with an **uncommon** (green) or better item in the client's bag;
4. an equipped uncommon or better item in the **character window**.

Also send a screenshot of the client's bag with these slots visible. Then switch Bagger on again.

### G3 - Background and border on a test slot

Run the two helper lines, then G3a. It shows four slots: empty, filled, empty, filled.

```text
/run BST=CreateFrame("Frame",nil,UIParent) BST:SetSize(180,60) BST:SetPoint("CENTER") local t=BST:CreateTexture() t:SetAllPoints() t:SetColorTexture(.04,.04,.05,1)
```

```text
/run BSS=function(n,l,a,s,y) local t=BST:CreateTexture(nil,l) if a:find("\\") then t:SetTexture(a) else t:SetAtlas(a) end t:SetSize(s,s) t:SetPoint("CENTER",BST,"LEFT",30+39*n,y or 0) return t end
```

**G3a**, background only:

```text
/run for n=0,3 do BSS(n,"BACKGROUND","bags-item-slot64",37) end for n=1,3,2 do BSS(n,"ARTWORK","Interface\\Icons\\INV_Misc_Bag_08",33) end
```

Screenshot beside the G2 one. Question: do the first two slots already have the client's border?

**G3b**, separate border on the last two slots:

```text
/run for n=2,3 do BSS(n,"BORDER","Interface\\Buttons\\UI-Quickslot2",64,-1) end
```

Screenshot. Questions: which pair looks like the client's slots, the left without or the right with
the border? Does the right pair's border touch its neighbour? If G2b named other art or another size,
run G3a or G3b with that name and size instead.

### G4 - Quality mark on the test slots

**G4a**, border style, in the colours of qualities 2 to 5 (green, blue, purple, orange):

```text
/run for n=0,3 do local c=ITEM_QUALITY_COLORS[n+2] BSS(n,"OVERLAY","Interface\\Common\\WhiteIconFrame",37):SetVertexColor(c.r,c.g,c.b) end
```

**G4b**, glow style. First `/reload` and repeat the two helper lines and G3a, so the styles do not
overlap:

```text
/run for n=0,3 do local c=ITEM_QUALITY_COLORS[n+2] BSS(n,"OVERLAY","bags-glow-white",37):SetVertexColor(c.r,c.g,c.b) end
```

Screenshot of each. Question: which one looks like the client's own mark in the G2 screenshot?

**G4c**, colours. Report the nine lines (quality, then r g b of each table; `nil` means missing).

```text
/run local B=BAG_ITEM_QUALITY_COLORS for q=0,8 do local a,b=ITEM_QUALITY_COLORS[q],B and B[q] print(q,a and a.r,a and a.g,a and a.b,b and b.r,b and b.g,b and b.b) end
```

### G5 - Highlights

With Bagger on, run the `BSM` line of G2b again. Then type this, point at a **Bagger** slot, and press
Enter. Report the lines (art, width, height; the slot is 37).

```text
/run local m=BSM() for _,f in ipairs({"GetHighlightTexture","GetPushedTexture"}) do local t=m[f](m) print(f,t and (t:GetAtlas() or t:GetTexture()),t and t:GetWidth(),t and t:GetHeight()) end
```

Clean up with `/reload`.

## 4. In-game checklist

Run with `/console scriptErrors 1` (or BugSack). Take a screenshot of the window **before** the
update, and keep the bags as they are until V10.

| # | Step | Expected | Spec |
|---|------|----------|------|
| V1 | `/reload`, log out and in, `/bagger debug` | No Lua error; `slot background:`, `slot border:` and `slot quality:` name the art the gates chose | FR-012 |
| V2 | Compare an empty slot with the client's slot (character window or bank) | Same background and border | US1-1, FR-001, FR-002, SC-001 |
| V3 | Compare a filled slot with an empty one | Same border; icon inside it; no second line | US1-2, FR-003 |
| V4 | Look at regular, specialty and keyring slots | Same background and border on all; neighbours do not touch | US1-3, FR-004 |
| V5 | Hover a slot, press and hold it | Highlight lines up with the border; pressed look as before the update | US1-4, FR-005 |
| V6 | Carry one item of each quality from poor to epic, and higher if available | Common: grey. Uncommon and up: the client's bag colour. Poor: none | US2-1, US2-2, FR-006, FR-007, SC-002 |
| V7 | Move a coloured item to an empty slot; swap it with a common one; sort the bags | The colour goes with the item; the slot it left shows none | US2-3, FR-009 |
| V8 | 20 moves, loots and stack merges in a row | No left-over colour | SC-005 |
| V9 | Look at an uncommon item of each category | Brackets and quality mark both visible and told apart | US2-4, FR-010, FR-014 |
| V10 | Compare with the screenshot from before the update | Same window size, positions, columns, order, brackets | US3-1, FR-013, FR-014, SC-003 |
| V11 | Stack count, running cooldown, a picked-up item, an empty specialty slot | Each shown as before; none covered | US3-3, US3-4, FR-015 |
| V12 | In combat: open, close, use a potion, drag, shift-click a link, loot an uncommon item | All work; the mark appears in combat; no "action blocked" | US3-2, FR-016 |
| V13 | Vendor, bank, mail; start a sort and cancel it | As before | FR-016 |
| V14 | After a full game restart, open the bags at once | Every mark is there, or appears without reopening the window | Edge case, FR-009 |
| V15 | Full inventory with the largest bags and the keyring; open repeatedly; `/bagger debug` | No visible delay; `last full refresh` close to before | SC-007 |
| V16 | In `Logic/SlotLook.lua` empty the three candidate lists, `/reload`, look, restore | All three lines read `plain`; dark square, thin line, coloured lines; V6 holds | FR-011, SC-006 |
| V17 | Do V16 with one list at a time | Only that piece is plain (the border too, if it is part of the background art and has no art of its own) | FR-011 |
| V18 | enUS client, if available: V2, V6 | Same look | FR-017 |
| V19 | The in-game checklists of 001 to 004 (their quickstart §4) | Every row passes unchanged | SC-004 |
