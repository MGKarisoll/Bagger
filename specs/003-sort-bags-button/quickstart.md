# Quickstart: Validating the Sort Bags Button

Contracts: [contracts/sort.md](./contracts/sort.md). Data shapes: [data-model.md](./data-model.md).

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

Item-action check (replaces the 001 grep for this name): the pickup call exists in `Compat.lua` only.

```bash
grep -rnE "PickupContainerItem" --include=*.lua --exclude-dir=specs --exclude-dir=tests --exclude-dir=.claude --exclude-dir=.specify .
```

Expected: matches in `./Compat.lua` only. The other names of the 001 check (`UseContainerItem`,
`SplitContainerItem`, `DeleteCursorItem`, `EquipItemByName`, `UseItemByName`, `SendMail`,
`PickupMerchantItem`) still give no match. `ClearCursor` appears in `./Compat.lua` only, and
`Compat.PickupItem` / `Compat.ClearCursor` are called from `./Sorter.lua` only.

Expected unit coverage:

- `Sort.Less`: pinned first (pinned-list order, then larger stack); category order; quality
  descending; class, subclass, item ID ascending; larger stack first; each rule applies only when
  the earlier ones tie; no use of names (facts with different `link` text but the same numbers
  compare equal); the same item set in 3 different starting arrangements gives the same target
  order; the same key in a specialty region (spec FR-007 to FR-007c, FR-007e, SC-007, SC-008).
- `Sort.Accepts`: bit overlap without a bit library; 0 and nil accept nothing.
- `Sort.NextMoves`: sorted bags give no move; merges, then stows, then places; smaller partial onto
  larger; general partial onto a specialty partial, never the reverse; an accepted item is stowed
  into the first accepting bag with room and stays in the general region when none has room; a
  pair in the `refused` set is neither stowed nor merged across regions and is placed in the
  general region instead; nothing
  leaves a specialty bag or enters a bag that does not accept it; each specialty bag is sorted
  inside; first wrong slot is fixed from a later slot; full bags are sorted by exchanges; keyring
  slots are never in a move; an occupied slot without quality, class ID, subclass ID or
  `maxStack` gives `NOT_READY` (also a quest item with no class ID); a locked slot gives `LOCKED`; a batch never uses a slot twice and respects `maxMoves`; repeated application on
  a simulated bag always ends, keeps every item total and ends in the target order (with batch
  sizes 1 and 4).
- `Sort.NewRun`: start checks in order (unavailable, combat, cursor, window); a start while
  waiting cancels (`CANCELLED`); the run goes on only after both the flush and the unlock, in
  either order; a flush while the batch's slots are still locked waits (not `STUCK`); unchanged
  unlocked slots after a settled move give `STUCK`; a changed slot outside the batch gives
  `CHANGED`; step limit; foreign lock or a lock without a slot gives `PLAYER`; a `LOCKED` plan
  waits and is planned again at the unlock; `OnRefused` for a move into a
  specialty bag records the pair and plans on, for any other move it gives `STUCK`; the refused
  set is empty in a new run; `Stop` from idle does nothing.
- `Compat`: `PickupItem` prefers `C_Container`, falls back to the global, is nil without both;
  `CursorBusy`; `ClearCursor` is nil-safe; `HasAtlas` is false without `C_Texture` or for an
  unknown name; `maxStack` and `itemFamily` in facts (`C_Item.GetItemFamily` first,
  else the global, nil without both); quality from `GetItemInfo` only when the container API gives none.
- `Sorter` (`tests/unit/sorter_spec.lua`, with stubs): a move is a pickup of `from` then `to`;
  a click during a run cancels without a message; `done` and `CANCELLED` print nothing, every
  other reason prints its text once; nothing is built or called while idle; a busy cursor after a
  pair gives one `ClearCursor` and the `OnRefused` action; the watchdog ignores a stale token and
  stops with `TIMEOUT` on a current one; each event maps to its reason, rejected event names are
  skipped.
- `Core`: `ns.Core.Say`; `HasPickup` / `HasItemFamily` in the debug line; the login steps include
  `Sorter.RegisterEvents` after `Inventory.RegisterEvents`.
- `Inventory`: `rec.family` per bag; `Flush` (only when a bag was rescanned) and
  `ITEM_LOCK_CHANGED` notify the sorter; nil-safe without it.
- `Layout.Group`: inside a category section, general-purpose slots precede specialty slots, each
  part in bag order; other sections unchanged.

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload` (as in 001 quickstart §2).

## 3. Client API gates (run BEFORE implementing; paste the output back)

G1 and G2 decide whether the feature can be built as specified: they are the first tasks, and a
failure stops the work. G3-G8 choose between fallbacks. G9 is needed only if S12 misses 15 seconds.

| # | Type in chat | Expected | If not |
|---|--------------|----------|--------|
| G1 | `/run print(C_Container and C_Container.PickupContainerItem, PickupContainerItem, CursorHasItem, GetCursorInfo, ClearCursor)` | At least one of the first two is a function; at least one of the next two is a function; the last is a function | Stop: sorting cannot be built (first two). Tell me which of the others is missing |
| G2 | Put two different items in backpack slots 1-2 and two more in slots 3-4, then: `/run local P=C_Container and C_Container.PickupContainerItem or PickupContainerItem P(0,1) P(0,2) print(GetCursorInfo()) C_Timer.After(1,function() P(0,3) P(0,4) end)` | Prints an empty line (the cursor is empty right after the pair: `GetCursorInfo()` returns nothing); slots 1 and 2 swap at once, slots 3 and 4 swap a second later, with no "action blocked" message | Stop: the client allows one move per click; the spec must be revisited. If only the print differs, tell me what it printed |
| G3 | `/run local b=CreateFrame("Button") print(b.SetNormalAtlas, C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("bags-button-autosort-up"))` then `/run local t=UIParent:CreateTexture() t:SetSize(64,64) t:SetPoint("CENTER") t:SetTexture("Interface\\Icons\\INV_Pet_Broom") C_Timer.After(5,function() t:Hide() end)` | First line: a function and a table (the default icon is available). Second line: a broom icon in the middle of the screen for 5 seconds | Tell me both results. No atlas: the broom icon is used. No broom either (blank or a green square): the text button `С` is used |
| G4 | `/run local f=CreateFrame("Frame") for _,e in ipairs({"MERCHANT_SHOW","MERCHANT_CLOSED","BANKFRAME_OPENED","BANKFRAME_CLOSED","MAIL_SHOW","MAIL_CLOSED","TRADE_SHOW","TRADE_CLOSED","PLAYER_REGEN_DISABLED"}) do print(e, pcall(f.RegisterEvent,f,e)) end` | `true` for every name | Names that print `false` are skipped; tell me which |
| G5 | `/run print(select(8, GetItemInfo(6948)))`, then `/run for b=0,4 do for s=1,C_Container.GetContainerNumSlots(b) do local i=C_Container.GetContainerItemInfo(b,s) if i and i.stackCount>1 then print(i.hyperlink,i.stackCount,(select(8,GetItemInfo(i.hyperlink)))) end end end` | First value `1` for the Hearthstone; then one line per stack of more than one item: the item, its count and its real maximum stack size | Stack merging needs another source |
| G6 | By hand: drag a full stack onto a partial stack of the same item | The partial becomes full and the rest returns to the source slot | Note what happened instead |
| G7 | `/run print(GetItemFamily, C_Item and C_Item.GetItemFamily) for b=1,4 do print(b, C_Container.GetContainerNumFreeSlots(b)) end` then (twice, the first call may print `nil nil` while the items load) `/run local f=C_Item and C_Item.GetItemFamily or GetItemFamily print(f(6265), f(2512))` | At least one function; per bag its free slots and family (0 = general-purpose); then `4 1` (Soul Shard, Rough Arrow). With a specialty bag: drag an item it accepts into it by hand, it goes in | Items are not moved into specialty bags; they are still sorted inside |
| G8 | With nothing on the cursor: `/run local C=C_Container for s=1,C.GetContainerNumSlots(0) do local l=C.GetContainerItemLink(0,s) if l then C.PickupContainerItem(0,s) print(l,GetCursorInfo()) ClearCursor() print(GetCursorInfo()) break end end` | First line: the item, then `item`, its ID and link; second line empty; the item is back in its slot and not greyed out | Tell me what it printed: the "refused drop" recovery (research R13) needs another way |
| G9 | Only if S12 misses 15 s. Four different items in backpack slots 1-4, then: `/run local P=C_Container and C_Container.PickupContainerItem or PickupContainerItem P(0,1) P(0,2) P(0,3) P(0,4) print(GetCursorInfo())` | Prints an empty line; slots 1 and 2 swap and slots 3 and 4 swap, with no error message | Several moves at once are not possible on this client: the 15-second target goes back to you |

## 4. In-game checklist (run on the client 2026-12-20; results in research.md § Checklist results)

| # | Steps | Expected | Spec |
|---|-------|----------|------|
| S1 | Open the window | A sort button with the default clean-up icon sits left of the `G`/`Г` button | FR-001, FR-002 |
| S2 | Hover the button | Tooltip "Сортировать сумки" (ruRU) / "Sort bags" (enUS) | FR-003 |
| S3 | Scatter items of several categories; click the button | Bags end up as: Hearthstone, Quest, Equipment, Consumables, Crafting, Miscellaneous, Junk, then empty slots; nothing is lost | FR-006, US1-1, SC-002 |
| S4 | Click again | Nothing moves, and the game shows no error message (also with a reagent bag equipped, T038) | US1-2, SC-004 |
| S5 | Split a stackable item into 3 partial stacks in general-purpose bags; click | At most one partial stack remains there (a specialty bag holding the item may keep one of its own); total unchanged | FR-008, US2-1, US2-2 |
| S6 | After a sort, look inside one group that has items of several qualities and kinds | Higher quality first; same kind together (kinds do not interleave); stacks of one item adjacent, fullest first | FR-007, US4-1/2/3, SC-007 |
| S6a | Shuffle the same items by hand into a different arrangement; sort again | Same arrangement as before (identical stacks may have traded places) | FR-007b, US4-4, SC-008 |
| S6b | Loot or buy an item after a sort; do not sort | It stays where the game put it; the window does not reorder by itself | FR-007d |
| S7 | Hover, then click the button during a sort | Button looks busy; tooltip says a click stops it; the click stops the sort with no message; the next click starts a new sort | FR-013, US1-4, US1-5 |
| S8 | Enter combat; open the window; click the button | The window opens as before; nothing moves; message "Сортировка невозможна в бою."; no "action blocked" | FR-011, US3-1, SC-005 |
| S9 | Start a sort on messy bags; pull a mob during it | Sort stops with "Сортировка остановлена: начался бой." (not the text of S8); does not resume after combat; item totals unchanged; no "action blocked" | FR-004, FR-011, FR-012, US3-2, SC-005 |
| S10 | During a sort, pick up an item with the mouse | Sort stops with a message; the item stays on your cursor | US3-3 |
| S10a | During a sort, use an item (eat, drink or a potion) by right-click | The item is used; the sort stops with the message that the bag contents changed | US3-3, FR-011 |
| S10b | During a sort, use the Hearthstone (then cancel the cast by moving) | The sort may carry on; nothing is lost or misplaced | US3-4 |
| S11 | Hold an item on the cursor; click the button | Nothing moves; message; item still on the cursor | Edge cases |
| S12 | Fill every general-purpose bag slot with items of all categories. Shuffle: swap by hand until no two neighbours belong together (or sort once, then move every second item to the other end). Click sort and time it with a stopwatch from the click until the button stops looking busy. Do this 3 times, shuffling again each time. Note the three times, your latency (hover the game menu button) and whether you could move the character without stutter | Each run finishes; the slowest is 15 s or less; no stutter. Slower: tell me the numbers; then G9 is run and the batch size is raised to 4, then 8 at most (plan § Complexity Tracking) | SC-003, SC-006, FR-010 |
| S13 | Close the Bagger window during a sort; reopen it and wait | Sort stops with a message in the client language; it does not start again by itself | FR-004, FR-011, FR-012 |
| S14 | Open a vendor during a sort; repeat with bank, mail and a trade; also close each of them during a sort | Sort stops with a message each time; nothing sold, deposited, mailed or traded | FR-009, FR-011 |
| S15 | Carry a quiver/soul bag/profession bag/reagent bag with room; put matching and non-matching items in general-purpose bags; sort | Matching items move into the specialty bag; it is sorted inside; nothing leaves it; non-matching items stay out; keys do not move | FR-005, FR-005a, FR-005b |
| S15a | Same with the specialty bag full | The extra matching items stay in the general-purpose bags, sorted with the rest; no error message | Edge cases |
| S15b | With the specialty bag in a middle bag slot, sort, then look at a group that has items in both kinds of bags, in both layouts | Items from general-purpose bags come first, then those in the specialty bag; each part in the order of S6 | Edge cases, US4-6, SC-007 |
| S15c | With the specialty bag in a middle bag slot and items of one category in both kinds of bags, do NOT sort; open the window in both layouts | In that group, items from general-purpose bags come before those in the specialty bag | FR-007d |
| S16 | Loot an item during a sort | The item is kept; the sort stops with the message that the bag contents changed; the next click sorts it in | Edge cases |
| S17 | Sort with "separate groups" on, then off | The window matches the bags in both layouts | FR-014 |
| S18 | `/reload`, login, then a full sort | No Lua errors (BugSack or `/console scriptErrors 1`) | SC-005, constitution gate |
| S19 | `/bagger debug` | The line of Compat flags includes `HasPickup=true` and `HasItemFamily` | Principle I |
| S20 | Switch the client to enUS (if you can) and repeat S2, S3 and S6 with the same items | English tooltip and messages; the same arrangement as on ruRU | FR-003, FR-007a, US4-5 |
| S21 | Watch the cursor during a whole sort of messy bags | No item ever appears on the cursor | Principle III, research R13 |
