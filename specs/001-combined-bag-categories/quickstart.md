# Quickstart & Validation: Combined Bag with Item Categories

**Feature**: `001-combined-bag-categories` | **Plan**: [plan.md](./plan.md)

## Prerequisites

- Lua 5.1 (or LuaJIT), `luarocks install busted`, `luarocks install luacheck`
- WoW Forever client (ruRU is fine) with script errors visible: `/console scriptErrors 1`
  (or BugSack, though Bagger must also be tested alone, per Principle V)

## 1. Offline checks (every change)

```bash
luacheck .
```

```bash
busted
```

Expected: luacheck reports 0 warnings and 0 errors, and all busted tests pass. The unit tests cover
[modules.md](./contracts/modules.md) § Pure modules: category precedence, class-table lookups for
every class ID 0–15, unknown and nil inputs, the layout of a full 180-slot inventory, and
`DB.Migrate(nil)`.

## 2. Install into the client

Link or copy the repo folder to `<WoW Forever>/Interface/AddOns/Bagger`, then `/reload`.

## 3. Verify client API assumptions (research R1–R7, R9, R13, R14)

Run each line in game. Record the results in research.md and set `## Interface:` in the `.toc`.

```text
/run print(GetBuildInfo())
/run print("C_Container", C_Container ~= nil, "Instant", GetItemInfoInstant ~= nil)
/run print("QuestInfo", (C_Container and C_Container.GetContainerItemQuestInfo or GetContainerItemQuestInfo) ~= nil)
/run local f=CreateFrame("Frame"); print("DELAYED event", pcall(f.RegisterEvent, f, "BAG_UPDATE_DELAYED"))
/run print("Item template", pcall(CreateFrame, "Button", nil, UIParent, "ContainerFrameItemButtonTemplate"))
/run print("Money", MoneyFrame_Update ~= nil, pcall(CreateFrame, "Frame", nil, UIParent, "SmallMoneyFrameTemplate"))
/run print("Template protected", CreateFrame("Button", nil, UIParent, "ContainerFrameItemButtonTemplate"):IsProtected())
/run print("GetItemInfo class/sub", select(12, GetItemInfo(6948)), select(13, GetItemInfo(6948)))
/run local f=CreateFrame("Frame"); for _,e in ipairs({"GET_ITEM_INFO_RECEIVED","QUEST_ACCEPTED","QUEST_REMOVED"}) do print(e, pcall(f.RegisterEvent, f, e)) end
/run print("C_Timer", C_Timer ~= nil and C_Timer.After ~= nil, "debugprofilestop", debugprofilestop ~= nil)
/run for _,n in ipairs({"ToggleBackpack","ToggleBag","OpenBag","OpenBackpack","OpenAllBags","ToggleAllBags","CloseBackpack","CloseBag","CloseAllBags"}) do print(n, type(_G[n])) end
/run print("BagFamily API", (C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots) ~= nil)
/run for _,n in ipairs({"SetItemButtonTexture","SetItemButtonCount","SetItemButtonDesaturated","SetItemButtonQuality","CooldownFrame_Set","ContainerFrame_UpdateCooldown"}) do print(n, type(_G[n])) end
/run local b=BaggerItemButton1; for k,v in pairs(b) do if type(v)=="table" and v.GetObjectType then print(k, v:GetObjectType(), v:GetName()) end end
/run local b=BaggerItemButton1; for i,r in ipairs({b:GetRegions()}) do print(i, r:GetObjectType(), r:GetName()) end
/run local b=BaggerItemButton1; local nt=b:GetNormalTexture(); print("normal", nt and (nt:GetTexture() or nt:GetAtlas()), b.baggerFrame and b.baggerFrame:IsShown())
/run for i=1,NUM_CONTAINER_FRAMES do local f=_G["ContainerFrame"..i]; if f then print(i, f:IsShown(), f.GetBagID and f:GetBagID(), f:GetID(), f.bagID) end end
/run print(NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS, C_Container.GetContainerNumSlots(5))
/run print("keyring", C_Container.GetContainerNumSlots(-1), C_Container.GetContainerNumSlots(-2), KEYRING_CONTAINER, BANK_CONTAINER)
/run print("fn", type(ToggleKeyRing), type(_G["ContainerFrame2"]), type(HasKey), type(GetKeyRingSize), type(C_Container.GetContainerNumFreeSlots))
/run print("free", C_Container.GetContainerNumFreeSlots(-1), "family", select(2, C_Container.GetContainerNumFreeSlots(-1)))
/run print("size", GetKeyRingSize and GetKeyRingSize(), C_Container.GetContainerNumSlots(-1))
/run local f=ContainerFrame2; print("f2", f:GetID(), f:IsShown(), f.GetBagID and f:GetBagID(), f.bagID, f.name, f:GetName())
/run print("cooldown API", type(C_Container.GetContainerItemCooldown), type(GetContainerItemCooldown))
/run print(type(MoneyFrame_SetType), type(MoneyFrame_Update), BaggerMoneyFrame ~= nil, BaggerMoneyFrame and BaggerMoneyFrame:IsShown())
/run BL = CreateFrame("Frame")
/run BL:RegisterEvent("BAG_UPDATE"); BL:RegisterEvent("BAG_UPDATE_DELAYED")
/run BL:SetScript("OnEvent", function(s, e, ...) print(e, ...) end)
/run print(BL, BL:IsEventRegistered("BAG_UPDATE"), BL:IsEventRegistered("BAG_UPDATE_DELAYED"))
/run BL:UnregisterAllEvents()
```

The first four keyring lines (research R14) were run on 2026-12-17 (client 1.60.1, ruRU) and are
verified: `keyring 32 0 -1 nil`, `fn nil table function function function` (`ToggleKeyRing` does not
exist), `free 27 family 0`, `size 8 32` (the keyring shows 8 slots, `GetKeyRingSize()`; 32 is the API
maximum). The `ContainerFrame2` line and the "window open" variants were not run. How the game opens the default keyring window is verified (2026-12-18: `B`, open all bags, opens it with the bags; Bagger hides it); T060 still needs:
whether `BAG_UPDATE` fires with bag `-1` on key
changes and growth (the `BL` listener lines above print each event with its bag ID; the check line
should print `true true`; the last line removes the listener, so run it when done; `/reload` also
removes it). Done 2026-12-18 in a multi-bag burst: `BAG_UPDATE -1` fires; still to run: add or remove a
single key with nothing else moving. Keep every `/run` line under 255 characters (the chat box limit;
a longer line prints nothing) and prefer several short lines.

The last two lines list the real child names of a Bagger item button (run after `/reload` with Bagger
installed); report them if item icons, counts or borders still look wrong. One more line gives the
template's own art: `/run print(BaggerItemButton1:GetNormalTexture(), BaggerItemButton1:GetNumRegions(), BaggerItemButton1:GetNumChildren())`.

Expected: `Template protected false` (see research R6 § Window in combat) and `GetItemInfo class/sub 15 0`
(item 6948 is the Hearthstone, always cached). If `GetItemInfoInstant` is missing **and**
`GetItemInfo` prints `nil nil`, classification cannot work on this build: stop and report before
implementing US2. If `BagFamily API` prints `false`, specialty bags cannot be told apart on this
build: every slot is treated as general-purpose (research R13); report it so row 24 can be marked
N/A.

The `ContainerFrame` line (row 2 diagnostics) prints, per default container frame: index, shown,
`GetBagID()`, `GetID()`, `.bagID`. Run it with a default bag window open next to Bagger and report
the output.

After installing Bagger, `/bagger debug` prints the build, the interface number, the active Compat
paths, any bag functions that could not be hooked and the last full refresh time. The other
checks above are only available as `/run` lines. It also prints `empty slot art: <name>`, the
texture chosen for empty slots (open the bags first); report it if empty slots look wrong
(`solid` means no client art worked and a plain dark square is drawn). It also prints
`slot frame: normal texture <path|none>, Bagger frame shown <bool>` for a button that is bound to a slot (its name is appended; open the bags first, otherwise it reads `no bound button yet`); every slot should
show the same thin Bagger frame and no blue template frame. If a blue frame persists, report that line.

> Amended by [005](../../005-item-slot-redesign/contracts/item-slots.md): the `empty slot art:` line
> is replaced by `slot background:`, `slot border:` and `slot quality:`, each with `client art (...)`
> or `plain`. The `slot frame:` line now ends `Bagger lines shown <bool>`: `true` with a plain
> border, `false` when the border is client art. No blue template frame is still expected.

## 4. In-game test checklist (constitution gate; maps to spec scenarios)

| # | Scenario | Expected | Spec ref |
|---|---|---|---|
| 1 | Log in, `/reload` | No Lua errors; window closed | SC-005 |
| 2 | Bag key, open-all key, click each bag slot | One Bagger window; no default bag frames | US1-1, FR-002 |
| 3 | Escape / bag key again | Window closes | US1-4 |
| 4 | Fill every slot, open the window, run `/bagger debug` | Every item shown once; free = 0/N; window fits on screen; last refresh < 50 ms | SC-001, SC-002 |
| 5 | Carry at least 3 different items of each category (18+ in total), e.g. a potion, food and a bandage; a sword, armour and arrows; linen cloth, an ore and a recipe; a spare bag, a key, the Hearthstone and a spell reagent; three grey items; three quest items | Count the items in the right group (in the category order) with the right corner-bracket colour: at least 95% correct and 100% carry some category colour. Note any misplaced item with its class/subclass | US2-1, SC-003 |
| 6 | Carry a grey-quality weapon | In Junk, not Equipment | US2-2, FR-010 |
| 7 | Carry a quest-starter item of a non-quest class | In Quest items | R4 |
| 8 | Hover several items | Tooltip normal; icon, count and cooldown readable | US2-4 |
| 9 | Click the `?` button | Legend lists six categories with colours, then the dimmed specialty-slot row | US2-5, FR-012, FR-014 |
| 10 | Empty one category | Its group takes no room; loot one → its items appear in their place in the order | US2-7, US2-8 |
| 11 | Enter combat, right-click a potion/food | Item used; no "action blocked" | US1-2, SC-007 |
| 12 | Loot during combat | Icon, count and colour update; groups re-lay out when combat ends | FR-014a |
| 13 | Open bags while in combat | Window opens, items usable | Edge case |
| 14 | Vendor: right-click to sell; buy something | Sells; money updates to match the default UI | FR-003, US3-2, SC-006 |
| 15 | Mail: attach an item. Trade: place an item. Bank: drag to bank | Same as default bags | FR-003 |
| 16 | Shift-click an item into chat; split a stack | Link inserted; split dialog works | FR-003 |
| 17 | Swap a bag for a different size (out of combat) | Slot count matches the new total | US1-5 |
| 18 | Move the window, `/reload`, log on another character | Position kept per character | FR-007 |
| 19 | Character with 0 money / large gold | Shows `0` copper / full value readable | US3-3, edge case |
| 20 | Fresh login with an uncached item | Shown as Miscellaneous, recoloured when info arrives | FR-011 |
| 21 | Disable all other addons, repeat 1–4 | Works standalone | Principle V |
| 22 | With the window closed, open a vendor, then leave; repeat at a mailbox, the bank, the auction house and a trade | Bagger window opens each time with no default bag frame, and closes on leaving. If it stays open here, or closes in row 23, the game may be calling `OpenAllBags()` with no argument (contracts/ui-window.md § Hook behaviour): stop and report | US1-6, FR-002a |
| 23 | Open the window with the bag key, then open a vendor and leave | Window stays open after leaving, as the default bags do | FR-002a |
| 24 | Equip a specialty bag (quiver, ammo pouch, soul shard or profession bag) with some empty slots; then fill every general-purpose slot | Its empty slots are dimmed and come last in the Empty area; the footer count leaves them out and reads 0/N once the general-purpose slots are full; an item put into a dimmed slot looks normal | FR-005, FR-014 |
| 25 | Open the window with a fresh character (or `BaggerDB = nil` and `/reload`) | No category names or "Empty"/"Пусто" text anywhere; one continuous grid: no row break or gap between categories, empty slots directly after the last item, in category order; a `G` (`Г` on ruRU) button sits left of `?`, not highlighted | FR-014, FR-017, US2-6 |
| 26 | Click the `G` button; hover it | Each group (and the empty slots) starts a new row with a small gap above; the button stays highlighted; the tooltip says "Separate groups: on" (ruRU: "Раздельные группы: вкл"); click again → continuous grid, tooltip "off" | FR-017, US2-9 |
| 27 | With separate groups on, `/reload`, then log on another character | Still on after `/reload`; the other character starts off and keeps its own choice | FR-017, US2-9 |
| 28 | In combat, click the `G` button (button highlight changes at once) | No "action blocked"; the layout changes when combat ends; items stay usable meanwhile | FR-017, FR-014a |
| 29 | Fill the bags (full inventory) with the button off, then on | Window fits on screen at the default scale in both states; `/bagger debug` last refresh < 50 ms | SC-001, SC-002 |
| 30 | Carry a Hearthstone (Miscellaneous), flat layout (button off) | The Hearthstone is the very first slot of the grid, then the Quest group follows without a break; it is not shown again in Miscellaneous; its bracket colour is Miscellaneous | FR-018, US2-10 |
| 31 | Same, with separate groups on | The Hearthstone sits alone at the start of the first row; the first category group starts on the next row; bracket colour unchanged | FR-018, FR-017, US2-10 |
| 32 | Move the Hearthstone to another bag / the last slot, `/reload` | It is still first; moving it does not reorder anything else | FR-018 |
| 33 | Carry keys in the keyring; open the window | Superseded by feature 002: the keys sit in the separate keyring block, not in the Miscellaneous group. See `specs/002-keyring-separate-section/quickstart.md` K1-K5 | FR-019 (see 002), US1-7 |
| 34 | Keyring with empty slots (8 slots on this client; no phantom empties up to 32); fill every general-purpose slot | Superseded by feature 002: the empty keyring slots are dimmed and form the keyring block, not part of the Empty area; the footer count still leaves them out and reads 0/N. See `specs/002-keyring-separate-section/quickstart.md` K1-K5 | FR-019, FR-005 (see 002) |
| 35 | Press the keyring key or button (verified 2026-12-18: `B` (open all bags) opens the default keyring window with the bags; Bagger hides it); add a key to a full keyring; open bags at a vendor | `BaggerFrame` opens/toggles; no default keyring window ("Связка ключей") appears next to Bagger | FR-020 |
| 36 | Right-click a key (e.g. at a locked door or lockbox), in and out of combat | The key is used like from the default keyring; no "action blocked" | FR-019, FR-003 |
| 37 | `/bagger debug` | Prints the keyring bag ID (`-1` expected) and its slot count (`GetKeyRingSize()`, 8 at the check, not 32); matches the §3 keyring lines | FR-021, R14 |
| 38 | Restart the client fully (not `/reload`), open the AddOns list | Bagger is listed under "Bags & Inventory", in English on every client language, and loads without errors. If the client has no addon categories, Bagger is listed as before: note it and remove the changelog entry | `Bagger.toc` `## Category` (added after this feature; no FR) |

Sorting is not part of this feature, so the constitution's "interrupted sort" check is N/A here.
