# Research: Combined Bag with Item Categories

**Feature**: `001-combined-bag-categories` | **Date**: 2026-12-17 | **Plan**: [plan.md](./plan.md)

This file resolves the unknowns in the plan's Technical Context. Items marked **VERIFY IN-GAME** are
decided here with a feature-checked fallback (constitution Principle I). They must still be
confirmed on the live WoW Forever client with the `/run` checks in [quickstart.md](./quickstart.md)
before the related task is marked done.

---

## R1. Client build and `## Interface:` value

- **Decision**: Read the value from the client with `/run print(GetBuildInfo())` (the 4th return is
  the interface number) and write it into `Bagger.toc`. Until it is confirmed, the `.toc` carries a
  placeholder and a `TODO(INTERFACE_VERSION)` comment, the same TODO the constitution has.
- **Rationale**: Neither the repo nor the spec records the build. The client's item class list
  (Warglaives, Cosmetic armour, modern Trade Goods subclasses, numeric class IDs) matches a
  Classic-Era-style client (1.14/1.15 engine), not a true 1.12 client. That is a strong hint, not
  proof.
- **Alternatives considered**: Hard-coding a Classic Era value (e.g. `11502`) was rejected because a
  wrong value marks the addon "out of date" or stops it loading.

- **Verified in game (2026-12-17)**: `print(GetBuildInfo())` gives `1.60.1 71427 Dec 10 2026 16001`: version 1.60.1, build 71427, interface `16001`. `Bagger.toc` now carries `## Interface: 16001` and the `TODO(INTERFACE_VERSION)` comment is gone.
- **Client updated (2026-12-18)**: `/bagger debug` now reports build 71542 (Dec 16 2026), interface 16001: the client was updated; the interface number is unchanged. The build 71427 above is the value at the time of the first verification. See "/bagger debug output, 2026-12-18".

## R2. Container API: `C_Container` vs legacy globals

- **Decision**: Use a small compatibility module (`Compat.lua`) that exposes `GetNumSlots(bag)`,
  `GetSlotFacts(bag, slot)` (item, lock and quest facts in one table) and `GetCooldown(bag, slot)`.
  Each one uses
  `C_Container.*` when it exists, otherwise the legacy global (`GetContainerNumSlots`,
  `GetContainerItemInfo`, `GetContainerItemQuestInfo`, `GetContainerItemCooldown`). It always
  returns one normalised table/tuple shape. **VERIFY IN-GAME**
- **Rationale**: Classic Era 1.14.4+ moved these functions into `C_Container`, with table returns.
  Older builds only have the globals, with positional returns. A single shim keeps the rest of the
  code independent of the build, as Principle I asks.
- **Alternatives considered**: Calling the APIs directly in each module was rejected because the
  build checks would be scattered across the code.

- **Verified in game (2026-12-17)**: `C_Container` exists and the quest-info function resolves (R4), so `Compat` uses the `C_Container` paths on this build (`/bagger debug`: `HasContainerAPI=true`). The T015a gate did not print the existence of `C_Container.GetContainerItemCooldown` on its own; the cooldown path stays OPEN (see the audit table, item R2-cooldown).

## R3. Item class / subclass IDs and quality (FR-012a)

- **Decision**: Get the class and subclass with `GetItemInfoInstant(itemID)` (returns 6 and 7 are
  `classID` and `subclassID`). It reads client-side DB data and never needs a server round trip.
  Get quality from the container slot info (`quality` / 4th legacy return). Fallback when
  `GetItemInfoInstant` is missing (**the case on this client**, see the verified note: the fallback is the active path): returns 12 and 13 of `GetItemInfo(link)`. If those are also nil
  (info not cached), the item is treated as "pending". **VERIFY IN-GAME**
- **Rationale**: The IDs are the same in every locale, so ruRU and enUS give identical results. The
  instant path makes "pending" items rare (SC-002, FR-011).
- **Alternatives considered**: Matching `itemType` strings was rejected because it breaks on the
  user's Russian client (FR-012a).

- **Verified in game (2026-12-17)**: `GetItemInfoInstant` is **missing** on this build. The `GetItemInfo` fallback is the ACTIVE path: `GetItemInfo(6948)` returns class `15` and subclass `0`, so class IDs are available without the instant API and US2 is not blocked.

## R4. Quest item detection

- **Decision**: An item is a Quest item when `GetSlotFacts(bag, slot)` reports `isQuestItem` or a
  non-nil `questID` (quest starter), **or** its `classID == 12`. If the quest-info API does not
  exist, use `classID == 12` alone. **VERIFY IN-GAME**
- **Rationale**: This matches the spec's category table ("class 12, plus anything the game flags as
  a quest item or starter").
- **Alternatives considered**: Scanning tooltips for "Quest Item" text was rejected because it is
  locale-dependent and slow.

- **Verified in game (2026-12-17)**: `C_Container.GetContainerItemQuestInfo or GetContainerItemQuestInfo` resolves (true), so the quest-info path is available; `classID == 12` still applies as well.

## R5. Taking over from the default bag frames (FR-002, FR-002a)

- **Decision**: Use `hooksecurefunc` (post-hooks) on `ToggleBackpack`, `ToggleBag`, `OpenBag`,
  `OpenBackpack`, `OpenAllBags`, `ToggleAllBags` (if it exists), `CloseBackpack`, `CloseBag` and
  `CloseAllBags`. Each open/toggle hook shows or toggles `BaggerFrame` and closes any default
  `ContainerFrameN` that the original call opened. Escape closes the window through
  `tinsert(UISpecialFrames, "BaggerFrame")`. Only carried-inventory bags (0 to `ns.Compat.MaxBag()` = `NUM_BAG_SLOTS` + `NUM_REAGENTBAG_SLOTS`) are
  intercepted; bank bags are left alone (out of scope). **VERIFY IN-GAME** (which functions exist,
  and the toggle behaviour in quickstart §4 rows 2, 3, 14, 22 and 23)
- **Hook behaviour**: Toggle functions toggle, open functions show and close functions hide. Nested
  calls are coalesced per `GetTime()` tick so the outermost call decides; the exact rules are in
  contracts/ui-window.md § Hook behaviour.
- **Opening and closing by the game (FR-002a)**: The vendor, bank, mailbox, auction house and
  trade windows open and close the default bags through the same hooked functions, so no
  window-specific events (`MERCHANT_SHOW` and the like) are needed. The default bags close on
  leaving such a window only if the game opened them; bags the player had already opened stay
  open. Bagger reproduces this with an `openedByGame` flag (contracts/ui-window.md § Hook
  behaviour). **VERIFY IN-GAME** (quickstart §4 rows 22 and 23; if the default bags on this client
  behave differently, compare with Bagger disabled and record the result here)
- **Rationale**: Principle II forbids overwriting Blizzard globals. Post-hooks keep the secure call
  chain intact, and default container frames are not protected, so closing them is allowed in
  combat.
- **Alternatives considered**: Replacing `ToggleBackpack` and the related globals (the old Bagnon
  approach) was rejected because it spreads taint. Re-parenting `ContainerFrame1..N` to a hidden
  frame was rejected because it changes Blizzard frames permanently and can confuse other UI that
  checks `IsShown()`.

- **Verified in game (2026-12-17)**: `ToggleBackpack`, `ToggleBag`, `OpenBag`, `OpenBackpack`, `OpenAllBags`, `ToggleAllBags`, `CloseBackpack`, `CloseBag` and `CloseAllBags` all exist as functions, so every hook target is present and the no-`ToggleAllBags` fallback is not needed. **Still to verify in game:** the toggle and game-open/close behaviour (quickstart §4 rows 14, 22 and 23); no evidence yet.

## R6. Item buttons that work in combat (FR-003, SC-007)

- **Decision**: Each slot gets a button created from `ContainerFrameItemButtonTemplate`. The button
  is parented to a hidden-size "bag holder" frame whose `GetID()` is the bag ID, and the button's own
  `SetID(slot)` is the slot. This is the parent/ID convention the template's OnClick, drag and
  tooltip code read. All buttons for the maximum possible slot count are pre-created out of combat
  at `PLAYER_LOGIN`, and pooled. During combat Bagger only updates textures, counts, cooldowns and
  colours; it calls `SetPoint`, `Show` and `Hide` on buttons only when `InCombatLockdown()` is
  false. **VERIFY IN-GAME** (template name and parent-ID convention on this build)
- **Window in combat**: The plan expects `IsProtected()` on a template button to be `false` on a
  Classic-Era-style build (quickstart §3); then `BaggerFrame:Show()`/`Hide()` are safe in combat.
  If it is `true`, the buttons make `BaggerFrame` protected, so opening or closing it in combat
  would be blocked. That conflicts with US1-2 and the edge case "opening it during combat", so it
  must be raised with the user and recorded in plan Complexity Tracking before implementation
  continues. As a safety net, `ns.UI` defers `Show`/`Hide` to `PLAYER_REGEN_ENABLED` when
  `BaggerFrame:IsProtected() and InCombatLockdown()`. **VERIFY IN-GAME**
- **Pool size and the in-combat bag-swap limit**: The pool holds `(ns.Compat.MaxBag() + 1) × 36`
  buttons, created at `PLAYER_LOGIN`. If a bag reports more than 36 slots, the pool grows the next
  time Bagger is out of combat. If the template is protected (quickstart §3) and a bag is
  equipped or enlarged during combat, buttons for the added slots cannot be shown until
  `PLAYER_REGEN_ENABLED`; every slot that existed before stays usable. This is the one exception
  FR-014a allows. If the template is not protected, the buttons are shown at once and there is
  no limit.
- **Rationale**: The Blizzard template keeps every default interaction (use, split, drag, link,
  vendor/bank/mail/trade). Not moving frames during combat prevents "action blocked" errors on builds
  where the template is secure.
- **Alternatives considered**: A custom `SecureActionButtonTemplate` with `type="item"` was
  rejected: it does not handle split, drag or vendor-sell for free, so it would reimplement the
  default behaviour.

- **Slot frame decision (issue #158)**: the template's blue frame art appeared on some buttons only (irregular,
  empty slots included), which made empty slots look like dimmed specialty slots. The source is unknown
  (probably the template's NormalTexture and/or decorative glows such as `NewItemTexture`/`flash`), so Bagger
  draws its own 1 px neutral frame (0.35, 0.40, 0.50) on BORDER on every slot, and suppresses the template's
  art (normal texture, `NewItemTexture`, `flash`, `BattlepayItemTexture`, `JunkIcon`, `UpgradeIcon`,
  `BagIndicator`, `ExtendedSlot`; `Highlight` and `Cooldown` untouched) on creation, on `OnShow` (HookScript) and
  in every `ItemButtons.Update`, all inside `pcall`. Layering: art < frame < icon < brackets < specialty overlay <
  count. **Verified in game 2026-12-18** (`/bagger debug` 12:46:41: `normal texture none, Bagger frame shown true (BaggerItemButton224)`, plus the slot frame screenshot); `/bagger debug` prints `slot frame: normal texture <path|none>, Bagger frame shown <bool>`.

- **Verified in game (2026-12-17)**: `CreateFrame("Button", nil, UIParent, "ContainerFrameItemButtonTemplate")` succeeds. `IsProtected()` returns `false false`, so `BaggerFrame` `Show`/`Hide` is safe in combat and no Complexity Tracking entry is needed. The `IsProtected` safety net in `ns.UI` stays as a guard. **Still to verify in game:** the parent-ID click/drag convention (needs the addon, T017/T026).

## R7. Update batching (Principle IV, FR-004)

- **Decision**: `BAG_UPDATE(bag)` marks the bag dirty. `BAG_UPDATE_DELAYED` flushes the dirty set:
  it rescans the dirty bags, reclassifies their items and re-lays out once. If the build lacks
  `BAG_UPDATE_DELAYED`, a one-shot `C_Timer.After(0, flush)` is used, or a one-frame `OnUpdate` that
  removes itself. `ITEM_LOCK_CHANGED` and `BAG_UPDATE_COOLDOWN` update only the affected buttons
  and never trigger a full re-layout, except that an unlock re-classifies the slot and requests a
  re-layout if its category changed. `GET_ITEM_INFO_RECEIVED` re-reads the pending slots for that
  item and requests a re-layout only if a category actually changed (FR-011, FR-014a). `PLAYER_MONEY` updates only the money
  display. A re-layout requested during combat sets `layoutPending` and runs on
  `PLAYER_REGEN_ENABLED`. **VERIFY IN-GAME** (`BAG_UPDATE_DELAYED`, `C_Timer` and the item/quest
  events exist)
- **Rationale**: This keeps the per-event cost proportional to what changed, with no `OnUpdate`
  polling.
- **Alternatives considered**: A full rescan on every `BAG_UPDATE` was rejected because looting
  fires several of them per second.

- **Verified in game (2026-12-17)**: `BAG_UPDATE_DELAYED`, `GET_ITEM_INFO_RECEIVED`, `QUEST_ACCEPTED` and `QUEST_REMOVED` register without error; `C_Timer.After` and `debugprofilestop` exist. Item-button helpers: `SetItemButtonTexture`, `SetItemButtonCount`, `SetItemButtonDesaturated`, `SetItemButtonQuality` and `CooldownFrame_Set` exist; `ContainerFrame_UpdateCooldown` is **missing**, so cooldowns are updated through `ns.Compat.GetCooldown` and `CooldownFrame_Set` (the code never calls `ContainerFrame_UpdateCooldown`).

## R8. Category colours and marking style (FR-009, FR-013)

- **Decision**: Each item gets two coloured right-angle corner brackets, on the top-right and
  bottom-left corners of its slot (two arms each, length = 3x thickness: 6 px at 2 px thickness, 4 plain textures per button), plus a
  coloured section header (headers were removed later, see plan.md § Amendment 2026-12-17). This replaces a full border, which is the shape the game uses for item quality.
  Default palette (in `Categories.lua`):

  | Category | Colour | Hex |
  |---|---|---|
  | Quest items | bright yellow | `#F2E14C` |
  | Equipment | teal | `#3CC8B4` |
  | Consumables | pink | `#E85A9C` |
  | Crafting materials | tan | `#C8964B` |
  | Miscellaneous | slate blue-grey | `#8494B0` |
  | Junk | dull red | `#A83C32` |

  None of these is close to a quality colour (grey `#9D9D9D`, white, green `#1EFF00`, blue
  `#0070DD`, purple `#A335EE`, orange `#FF8000`, artifact gold `#E6CC80`, heirloom light blue `#00CCFF`). Because the shape is also
  different, a category mark is not mistaken for rarity even where hues are near. The quality
  border is left as the template draws it.
- **Rationale**: Two cues (shape and hue) satisfy FR-013. Corner brackets leave the icon, count, cooldown
  and lock overlay unobstructed (FR-009).
- **Alternatives considered**: Tinting the whole icon was rejected because it hides the icon and the
  lock desaturation. A full coloured border was rejected because it collides with the quality
  border.
- **Update 2026-12-17**: after in-game review of the T033 stripe the user chose top-right and
  bottom-left corner brackets instead. A 3 px left-edge stripe was not visible enough and clashed
  with the template's frame art; brackets sit on the slot's outer corners, above the frame art
  (OVERLAY sub-level 5), and stay clear of the icon centre, count and cooldown. Arm length is 3x the thickness (6 px at 2 px thickness; changed from 11 px on 2026-12-17). Length and
  thickness are the constants `BRACKET_LENGTH` / `BRACKET_THICKNESS` in `UI/ItemButtons.lua`.
- **Update 2026-12-18 (R6, issue #158)**: the "template's frame art" the brackets sat above is now suppressed;
  Bagger's own 1 px slot frame (BORDER) is the only frame, below the brackets.

## R9. Money display (FR-015, FR-016)

- **Decision**: Embed a frame from `SmallMoneyFrameTemplate`, update it with
  `MoneyFrame_Update(frame, GetMoney())` on `PLAYER_MONEY` and on show, and use
  `MoneyFrame_SetType(frame, "PLAYER")` where available. **VERIFY IN-GAME**
- **Rationale**: It matches the default UI exactly (SC-006), shows coin icons, and shows `0c` for
  zero.
- **Alternatives considered**: Custom gold/silver/copper formatting was rejected because it would
  duplicate code the game already ships.

- **Verified in game (2026-12-17)**: `MoneyFrame_Update` exists and a `SmallMoneyFrameTemplate` frame is created without error. `MoneyFrame_SetType` was not checked; keep it guarded.

## R10. Saved settings (FR-007)

- **Decision**: Use `BaggerDB = { version = 1, chars = { ["Realm-Name"] = { position = { point,
  relativePoint, x, y } } } }`, declared as `## SavedVariables: BaggerDB`. `DB.lua` holds a pure
  `Migrate(db)` (nil → v1). Position is saved on `OnDragStop` and restored on `PLAYER_LOGIN`.
- **Rationale**: This follows the constitution's Technical Constraints (versioned, account-wide
  table with realm/character keys, migrations).
- **Alternatives considered**: `SavedVariablesPerCharacter` was rejected because it does not follow
  the constitution's layout.

## R11. Testing and lint toolchain

- **Decision**: Use `busted` for unit tests in `tests/unit/` (configured by `.busted`, because the
  default `spec/` directory name would be confused with Spec Kit's `specs/`). Tests cover
  `Categories`, `Classifier`, `Layout` and `DB.Migrate`, which are pure modules loaded with a tiny
  stub of the addon-table vararg. `luacheck` is configured by `.luacheckrc` with `std = "lua51"`
  plus a `read_globals` list of the WoW API used. The in-game checklist lives in quickstart.md.
- **Rationale**: These are the constitution's quality gates.
- **Alternatives considered**: A full WoW API emulator (e.g. wowmock) was rejected; pure-logic tests
  are enough at this size (Principle V).

## R12. Libraries

- **Decision**: No third-party libraries (no Ace3, no LibStub).
- **Rationale**: Everything needed (events, frames, money, saved variables) is native, and
  Principle V requires a justification that does not exist here.

## R13. Specialty bags: empty slots and the free-slot count (FR-005, FR-014)

- **Decision**: A bag is a specialty bag when its bag family is not 0. `Compat.GetBagFamily(bag)`
  returns the second value of `C_Container.GetContainerNumFreeSlots(bag)` when it exists,
  otherwise of the legacy global `GetContainerNumFreeSlots(bag)`. The backpack is always 0. If
  neither function exists, every bag is treated as general-purpose: nothing is dimmed and the
  count covers every slot, which is the behaviour before this decision. A nil family from an
  existing function is treated as 0 too. **VERIFY IN-GAME**
  (quickstart §3)
- **Marking**: An empty slot of a specialty bag is dimmed with a black overlay at 55% alpha. The
  overlay is a plain texture on the button, so it can change during combat like the category
  brackets. The legend has one row explaining it. Dimming uses no hue, so it cannot be confused
  with a category or quality colour (FR-013).
- **Ordering and count**: In the Empty area, general-purpose empty slots come first and
  specialty empty slots follow (pure, in `Layout.Group`). `Inventory:FreeAndTotal()` counts
  general-purpose slots only.
- **Rationale**: A specialty slot rejects most items, so showing it as an ordinary free slot
  makes drags fail and overstates free space (spec Clarifications, 2026-12-17). The bag family
  is numeric, so it is locale-independent like the class IDs.
- **Alternatives considered**: A separate labelled area per bag type was rejected by the user in
  favour of one Empty area. Reading the family from the bag item with `GetItemFamily` was
  rejected as a second fallback path with no known client that needs it (Principle V).
- **Verified in game (2026-12-17)**: `C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots` resolves (true), so the bag-family path is available.

## R14. Keyring in the combined window (FR-019, FR-020, FR-021)

- **Decision**: Show the keyring's slots in the combined window, after the carried bags. The bag
  ID comes from `ns.Compat.KeyringBag()` (a number or nil), never a literal elsewhere. The
  keyring is **always a specialty bag** for Bagger: its BagSlots get `specialty = true` whatever
  `GetBagFamily` returns for it (a key-ring family is non-zero in Classic, but a nil/0 answer
  must not turn its empty slots into "free slots"). So by the existing rules (FR-005, FR-014,
  R13) its empty slots are dimmed, placed after the general-purpose empty slots, and excluded
  from the footer count. Keys are class 13, which `data-model.md` already maps to MISC.
  `KeyringBag()` returns `KEYRING_CONTAINER` when that global is a number and
  `C_Container.GetContainerNumSlots` of it is above 0; otherwise nil (rule fixed by the
  verified results below: the global exists and equals `-1`, so no literal fallback is needed).
  **Slot count**: `ns.Compat.GetNumSlots(KeyringBag())` returns `min(GetKeyRingSize(), API count)`
  when `GetKeyRingSize` is a function and returns a positive number, and the API count only when
  `GetKeyRingSize` is missing. The API count (32) is the keyring's maximum capacity, not its
  visible size (8 and growing as keys are added), so using it would add phantom empty slots.
  Inventory and ItemButtons call `GetNumSlots` like for any bag and need no special case.
  `GetBagFamily(KeyringBag())` stays what the API says (0 here); `Inventory` forces specialty.
- **Verified in game (2026-12-17, client 1.60.1 build 71427, ruRU, 19:51-19:52; default keyring
  window not opened for these lines)**:
  - `print("keyring", C_Container.GetContainerNumSlots(-1), C_Container.GetContainerNumSlots(-2), KEYRING_CONTAINER, BANK_CONTAINER)`
    -> `keyring 32 0 -1 nil`: bag `-1` reports 32 slots, `-2` reports 0, `KEYRING_CONTAINER` exists
    and equals `-1` (agrees with the default window's bag), `BANK_CONTAINER` is nil here.
  - `print("fn", type(ToggleKeyRing), type(_G["ContainerFrame2"]), type(HasKey), type(GetKeyRingSize), type(C_Container.GetContainerNumFreeSlots))`
    -> `fn nil table function function function`: **`ToggleKeyRing` does not exist**;
    `ContainerFrame2`, `HasKey`, `GetKeyRingSize` and `C_Container.GetContainerNumFreeSlots` exist.
  - `print("free", C_Container.GetContainerNumFreeSlots(-1), "family", select(2, C_Container.GetContainerNumFreeSlots(-1)))`
    -> `free 27 family 0`: 27 free of 32 per the API (5 keys carried); the bag family is **0**, so the
    "family ~= 0 means specialty" rule would call the keyring general-purpose: `Inventory` must force
    specialty for the keyring bag (T056).
  - `print("size", GetKeyRingSize and GetKeyRingSize(), C_Container.GetContainerNumSlots(-1))`
    -> `size 8 32`: the real, visible keyring size is 8 (5 keys + 3 empty, as in the default window,
    which grows as keys are added); 32 is the maximum capacity.
  - Earlier diagnostic (2026-12-17 18:30, not rerun): `ContainerFrame2` is the default keyring window
    with `GetBagID()` -1 and `GetID()` -1; `NUM_CONTAINER_FRAMES` is 7.
  - **Not run**: the "window open" variants (the lines above with the default keyring window open),
    including the `ContainerFrame2` line with `IsShown()`; the frame's bag ID comes from the earlier
    ContainerFrame diagnostic only.
- **Still VERIFY IN-GAME (carried into T060)**:
  - How the game opens the default keyring window (bag bar keyring button, key binding, which
    function: `ToggleKeyRing` does not exist). **Update 2026-12-18 (VERIFIED, R14-window)**: the
    open-all-bags key `B` opens it together with the bags, and Bagger hides it (user's words; see
    "Keyring window result (R14-window), 2026-12-18"). Bagger hides the default `ContainerFrameN`
    whose bag ID is the keyring bag whenever it is shown (see below).
  - Whether `BAG_UPDATE` fires with bag `-1` when a key is added or removed, and when the keyring
    grows (a new key past the current size): if not, record the actual event here.
    **Update 2026-12-18**: `BAG_UPDATE -1` fires on this client (in a multi-bag burst); the stand-alone
    key case and growth are still not isolated (PARTIAL; see "BAG_UPDATE keyring listener, 2026-12-18").
  - That `SetID(-1)` works on an item button holder (quickstart row 36, right-click use of a key).
- **Default window and triggers**: `ToggleKeyRing` does not exist, so it is not hooked. `ToggleBag`,
  `OpenBag` and `CloseBag` with the keyring bag ID count as bag triggers like any carried bag.
  Because the game's way of opening the keyring is not known, the default `ContainerFrameN` whose bag
  ID is the keyring bag is hidden after each bag hook and also whenever it is shown (`HookScript`
  `OnShow` on the existing `ContainerFrameN`; default container frames are not protected, same as
  R5), so the default keyring window never stays open next to Bagger. `BAG_UPDATE(bag)` for the
  keyring bag is expected to fire (still to verify, above).
- **Buttons**: a bag holder with `SetID(keyringBag)` and pool buttons as for any bag (R6); the pool
  holds the keyring's real size (8 on this client, from `GetNumSlots`; it may grow, and the pool
  grows out of combat; `SetID` with a negative number must be accepted: VERIFY IN-GAME,
  quickstart row 36 right-click use).
- **Rationale**: keys are items the player uses (lockpicking, doors) and the separate default window
  was the one thing left outside the combined bag (the user asked for it on 2026-12-17). Reusing
  the specialty rule adds no new display concept.
- **Alternatives considered**: a separate Bagger keyring window was rejected (a second window defeats
  the feature); hard-coding `-2` or `-1` in several modules was rejected (Principle I: this client
  differs from Classic; one `Compat` function owns the answer); a "keyring" category was rejected
  (YAGNI: keys are Miscellaneous like any other class 13 item).
- **`/run` lines** (one per line, each under 255 characters). The first four were run on 2026-12-17
  (results above); the fifth is the size line:

  ```text
  /run print("keyring", C_Container.GetContainerNumSlots(-1), C_Container.GetContainerNumSlots(-2), KEYRING_CONTAINER, BANK_CONTAINER)
  /run print("fn", type(ToggleKeyRing), type(_G["ContainerFrame2"]), type(HasKey), type(GetKeyRingSize), type(C_Container.GetContainerNumFreeSlots))
  /run print("free", C_Container.GetContainerNumFreeSlots(-1), "family", select(2, C_Container.GetContainerNumFreeSlots(-1)))
  /run print("size", GetKeyRingSize and GetKeyRingSize(), C_Container.GetContainerNumSlots(-1))
  ```

## R15. Pinned items (FR-018)

- **Decision**: One ordered table `ns.Layout.PINNED_ITEMS = { 6948 }` in `Logic/Layout.lua`,
  consumed by `Group`, which puts matching occupied slots into a leading `PINNED` section. Match by
  numeric item ID (`facts.itemID` from the container info, available even while class info is
  pending). The slot's category is untouched, so the bracket colour is still Miscellaneous
  (Hearthstone: class 15). In the flat layout the section just leads the grid; in the separated
  layout it is a group of its own (no gap above it, being first).
- **Rationale**: the Hearthstone is used constantly and is Miscellaneous by class, so its place in the
  order would otherwise depend on bag position. A pure ordering rule needs no WoW API and is
  unit-tested (Principle IV, workflow gate); a list rather than one constant lets more IDs be pinned
  without touching the algorithm, at the cost of one table.
- **Alternatives considered**: a "HEARTHSTONE" category was rejected (it would add a seventh colour and
  a classification rule for one item); matching by item name was rejected (ruRU, FR-012a);
  sorting by a priority number inside `Compute` was rejected (layout must stay a pure geometry
  function).

## VERIFY IN-GAME audit, 2026-12-17 (T041) — COMPLETE 2026-12-18

Audit of every **VERIFY IN-GAME** item in R1-R14 against the recorded results (T015a gate, `/bagger
debug` output, the later diagnostics and the user's screenshots). This is a documentation audit: no
game was run for it and nothing here is guessed. **VERIFIED** means a recorded in-game result with
its date; **OPEN** means no evidence yet, with the exact step that closes it; no item FAILED, so no
`Compat.lua` change is needed (every current result confirms the existing fallbacks). Client for the
evidence: 1.60.1, build 71427 (until 2026-12-17), build 71542 from the 2026-12-18 output; interface 16001, ruRU.

| Item | To verify | Outcome | Evidence or closing step |
|---|---|---|---|
| R1 | Build and `## Interface:` | VERIFIED | `print(GetBuildInfo())` -> `1.60.1 71427 Dec 10 2026 16001` (2026-12-17); `Bagger.toc` carries 16001. |
| R2 | `C_Container` path active | VERIFIED | `C_Container ~= nil` true (T015a); `/bagger debug`: `HasContainerAPI=true` (T026). |
| R2-cooldown | `C_Container.GetContainerItemCooldown` exists (feeds `Compat.GetCooldown`) | VERIFIED | `print("cooldown API", type(C_Container.GetContainerItemCooldown), type(GetContainerItemCooldown))` -> `cooldown API function nil` (2026-12-17 20:57:48): the `C_Container` function exists, the legacy global is nil, so the `C_Container` path is the active one. A cooldown shown on a hovered item (row 8) is a separate check and stays NOT TESTED. |
| R3 | `GetItemInfoInstant`, class/subclass source | VERIFIED | `GetItemInfoInstant` missing; `GetItemInfo(6948)` -> class 15, subclass 0 (T015a). `/bagger debug`: `HasInstantInfo=false`. The fallback is the active path; US2 is not blocked. |
| R3-classes | Items of every category land in the right group | VERIFIED | 2026-12-18 user statement "ok" for the category mix and the individual item checks (rows 5, 6, 10, 20; no misplaced item reported). Limits: the 95% count, the exact items and which uncached item were not given (see "Checklist batch results, 2026-12-18"). Earlier: grouping and bracket colours seen in screenshots. |
| R4 | Quest-info API | VERIFIED | `GetContainerItemQuestInfo` resolves, true (T015a); `/bagger debug`: `HasQuestInfo=true`. |
| R4-behaviour | A quest-starter item of a non-quest class is classified Quest | VERIFIED | 2026-12-18 user statement "ok" (row 7, with rows 5, 6, 8, 10, 20; see "Checklist batch results, 2026-12-18"). Limit: the item was not named. |
| R5-existence | All hook targets exist | VERIFIED | All nine functions are `function`, including `ToggleAllBags` (T015a); `/bagger debug`: `hooks missing: none` (T026). |
| R5-takeover | Bag key, open-all key, bag-slot click give one Bagger window and no default frame | VERIFIED | 2026-12-18 user statement "ok" for pressing the bag key, the open-all key and clicking each bag slot (rows 2, 3; see "Checklist batch results, 2026-12-18"). Limit: no screenshot and no per-key detail. Earlier: `/bagger` opens one window, no default frame in screenshots. |
| R5-game-open | The game's own opening and closing at vendor, mail, bank, AH, trade (`openedByGame`) | VERIFIED | 2026-12-18 (row 23 added, user: "Stayed open": a window opened with the bag key stays open after leaving a vendor, the `openedByGame=false` path; row 22 covers the game's own opening and closing; limits: vendor/other windows not itemised, no screenshot). Earlier: PARTIAL, 2026-12-18 user statement "works" for attaching/dragging items and "window opens and closes with each window" (rows 15, 16, 22; see "Checklist batch results, 2026-12-18"). Limits: which windows were tried and which one opened/closed Bagger were not itemised. If row 22 had failed, the bare `OpenAllBags()` question would have been raised: it was not. |
| R6-template | `ContainerFrameItemButtonTemplate` can be created | VERIFIED | `pcall(CreateFrame, ..., "ContainerFrameItemButtonTemplate")` succeeded (T015a); the pool buttons display. |
| R6-protection | Template button protection | VERIFIED | `IsProtected()` -> `false false` (T015a). The `ns.UI` guard stays as a safety net. |
| R6-children | Template child objects | VERIFIED | Diagnostics: only Cooldown and IconQuestTexture named, 11 unnamed Textures, no FontString; Bagger draws its own icon and count (PR #85, #89). Display of icons, counts, brackets and empty-slot art confirmed in screenshots (T026, T036, T060). |
| R6-click | Parent-ID convention: right-click use, drag, split, link, bank/mail/trade | VERIFIED | Right-click use in combat: row 11 PASS (R6-combat). 2026-12-18 user statements "works" (rows 15, 16: attach/drag, shift-click, split) and "ok" (rows 35, 36: keyring bag `-1` key use); see "Checklist batch results, 2026-12-18". Limits: which windows, in or out of combat for the key, and whether a key was used at a lock were not itemised. |
| R6-combat | Window open and item use in combat | VERIFIED | 2026-12-18 user statements (no screenshot): row 13 "Both worked" (the window opened in combat and the items were usable) and row 11 (right-clicking a potion/food used it), no Lua or "action blocked" error ("In combat, no errors"). Verified in game: the template-driven secure click path with `ContainerFrameItemButtonTemplate` buttons whose `IsProtected()` is false (R6-protection). Limits: the exact item, the number of tries and the fight were not described. Not covered by this row: a loot while in combat (row 12, PASS 2026-12-18: the item appeared within about 1-2 seconds, count and colour correct, in place after combat, user "All correct"; see "Row 12 passed and T036 completed, 2026-12-18") and the combat-`/reload` pool gap noted in T026 (not run). |
| R7-events | `BAG_UPDATE_DELAYED`, `GET_ITEM_INFO_RECEIVED`, `QUEST_ACCEPTED`, `QUEST_REMOVED` register; `C_Timer.After`, `debugprofilestop` exist | VERIFIED | All registered without error, both functions exist (T015a). |
| R7-helpers | Item-button helpers | VERIFIED | `SetItemButtonTexture/Count/Desaturated/Quality` and `CooldownFrame_Set` exist; `ContainerFrame_UpdateCooldown` is missing, and the code never calls it (grep: no use), cooldowns go through `Compat.GetCooldown` and `CooldownFrame_Set` (T015a). |
| R7-timing | Last full refresh under 50 ms | VERIFIED | 2026-12-18: `14.69 ms` (12:29) and `7.45 ms` (12:46, right after a `/reload`), neither on a full inventory; `3.04 ms` (12:52, inventory state unstated). **Full inventory (0/76, user: "Yes, it was full"): `3.69 ms` (13:05:11, one reading): the "under 50 ms on a full inventory" part is VERIFIED.** **Burst-loot: `6.17 ms` (13:23:21, one reading, taken right after looting several items quickly): the "under 50 ms after a burst" part is VERIFIED** (item count and burst duration not stated). **In combat with the window open (13:25:33): `last full refresh` stayed `6.17 ms`, no Lua or "action blocked" error (user: "In combat, no errors"): the layout is deferred to `PLAYER_REGEN_ENABLED` as designed.** The after-combat reading was not provided. |
| R8 | Brackets (a decision, not a VERIFY item) | VERIFIED | Brackets visible in screenshots (T036, T060). |
| R9-template | `SmallMoneyFrameTemplate` frame can be created; `MoneyFrame_Update` exists | VERIFIED | Both true (T015a). |
| R9-setType | `MoneyFrame_SetType` exists | VERIFIED | `print(type(MoneyFrame_SetType), type(MoneyFrame_Update), BaggerMoneyFrame ~= nil, BaggerMoneyFrame and BaggerMoneyFrame:IsShown())` -> `function function true true` (2026-12-17 20:58:18). The call in `UI/Money.lua` stays guarded. |
| R9-render | The frame renders at the footer, coin icons, `0c`, six-figure width (320) | VERIFIED | One screenshot (2026-12-17): `BaggerMoneyFrame` exists and is shown; at the right end of the footer it shows `32` gold, `21` silver, `59` copper with coin icons, readable, not overlapping the `26/76` text at width 320. 2026-12-18 user statement "gold is changing" (row 14, sell and buy): the update after a vendor transaction works (limit: the match with the default UI was not stated). 2026-12-18 user statement "Zero money shows 0c, large gold is readable" (row 19): `0c` for zero money and a readable large amount. `MoneyFrame_SetType` and `MoneyFrame_Update` exist (R9-setType). Limits: whether the large amount reached six figures and its clearance from the free/total text were not itemised; no screenshot for those. |
| R13-api | Bag-family API exists | VERIFIED | `C_Container.GetContainerNumFreeSlots or ...` resolves (T015a); `/bagger debug`: `HasBagFamily=true`; on the keyring it returns family 0 (R14). |
| R13-specialty | A real specialty bag is dimmed and left out of the footer count | VERIFIED | 2026-12-18 user statement "ok" for a real specialty bag (row 24; see "Checklist batch results, 2026-12-18"). Limits: which bag, and the 0/N and dimmed-slot-item details were not itemised. Earlier: keyring case (row 34). |
| R14-facts | Keyring bag `-1`, `KEYRING_CONTAINER`, `GetKeyRingSize` | VERIFIED | `keyring 32 0 -1 nil`, `fn nil table function function function`, `free 27 family 0`, `size 8 32` (2026-12-17). `ContainerFrame2` is the keyring window (earlier diagnostic, 18:30). `NUM_BAG_SLOTS` 4, `NUM_REAGENTBAG_SLOTS` 1, bag 5 holds 8 slots. |
| R8-emptyart | Empty-slot art candidate list: which one the client accepts | VERIFIED | `/bagger debug` 2026-12-18: `empty slot art: bags-item-slot64`, the first candidate of the list (atlas `bags-item-slot64` works on this client). Whether it looks right on screen is a separate visual check (see "Slot art inconsistency"). |
| R14-size | Keyring size reported by Bagger (bag `-1`, 8 slots, not 32) | VERIFIED | `/bagger debug` 2026-12-18: `keyring bag: -1, slots: 8` (T059/T060 row 37 output). Also R14-facts. |
| R14-togglekeyring | `ToggleKeyRing` is absent and Bagger reports it | VERIFIED | `/bagger debug` 2026-12-18: `hooks missing on this build: ToggleKeyRing`. Expected: the function does not exist on this client (R14). |
| R6-slotframe | Bagger-owned slot frame shown on every button | VERIFIED | 2026-12-18 12:46:41 (current main, 2fe2b4e): `slot frame: normal texture none, Bagger frame shown true (BaggerItemButton224)`: the template's normal texture is cleared and the Bagger frame is shown on a button bound to a slot. Together with the 2026-12-18 screenshot (every slot has the same thin frame, no template blue frame). The earlier `shown false` line (unbound `BaggerItemButton1`) was the diagnostic bug fixed in commit 5027c96. |
| R14-window | How the game opens the default keyring window; Bagger hides it | VERIFIED | 2026-12-18, user's own words in chat (ruRU client 1.60.1, build 71542), asked which key or button opens the default keyring window and whether Bagger keeps it hidden: "`B` opens all bags", then, asked whether `B` also opens the keyring: "`B` opens the keyring too, Bagger hides it". So the open-all-bags key opens the default keyring window together with the bags, and Bagger hides it (the Bagger window is shown instead). Limits: no screenshot; whether a separate keyring button or key binding exists, and whether the default window flashes briefly before being hidden, were not reported; only the `B` route was named. See "Keyring window result (R14-window), 2026-12-18". |
| R14-event | `BAG_UPDATE` fires with bag `-1` on a key change and on growth | PARTIAL (accepted 2026-12-18) | 2026-12-18 listener (see "BAG_UPDATE keyring listener, 2026-12-18"): `BAG_UPDATE -1` printed (x4) in one burst with bags 3 and 0, then one `BAG_UPDATE_DELAYED`. So the event does fire for bag `-1` on this client. Not isolated: the burst also moved items in bags 0 and 3 and the user did not say which step caused it, so a stand-alone key add/remove and keyring growth (`GetKeyRingSize()` growing) are not shown. Close: add or remove a single key with nothing else moving and report whether `BAG_UPDATE -1` prints. |
| R14-setid | `SetID(-1)` works on an item-button holder | VERIFIED | 2026-12-18 user: "ok" for the keyring checks (rows 35, 36: a key can be used); see "Checklist batch results, 2026-12-18". Limits: whether it was used at a lock or only right-clicked, and in or out of combat, were not itemised. |

**Summary** (updated 2026-12-18 after the full-inventory results, see "Full inventory results, 2026-12-18"; R7-timing moved from OPEN to PARTIAL, then to VERIFIED on 2026-12-18 after the in-combat reading, see "In-combat reading, 2026-12-18"): 22 VERIFIED
(R1, R2, R2-cooldown, R3, R4, R5-existence, R6-template, R6-protection, R6-children, R6-slotframe, R6-combat, R7-events,
R7-helpers, R8, R8-emptyart, R9-template, R9-setType, R13-api, R14-facts, R14-size, R14-togglekeyring, R7-timing),
0 FAILED, 1 PARTIAL (R9-render), 9 OPEN (R3-classes, R4-behaviour, R5-takeover, R5-game-open,
R6-click, R13-specialty, R14-window, R14-event, R14-setid); 32 rows
in all (counts after the 2026-12-18 12:46 `/bagger debug` output) (the first audit counted 14 VERIFIED, 0 FAILED, 14 OPEN; 2026-12-17: 16 VERIFIED, 1 PARTIAL, 11 OPEN, 28 rows). 2026-12-18, rows 11 and 13: R6-combat OPEN -> VERIFIED, giving 22 VERIFIED, 0 FAILED, 1 PARTIAL, 9 OPEN, 32 rows). T041 stays unticked in `tasks.md` until the PARTIAL and OPEN rows are closed.

**Update 2026-12-18 (checklist batch, see "Checklist batch results, 2026-12-18")**: R3-classes, R4-behaviour, R5-takeover, R6-click, R13-specialty and R14-setid OPEN -> VERIFIED; R5-game-open OPEN -> PARTIAL (row 23 not covered); R9-render stays PARTIAL (the vendor update is verified; `0c` and six-figure gold are not). **Totals now: 28 VERIFIED, 0 FAILED, 2 PARTIAL (R5-game-open, R9-render), 2 OPEN (R14-window, R14-event); 32 rows in all.** (Before the batch: 22 VERIFIED, 1 PARTIAL, 9 OPEN.) T041 stays unticked in `tasks.md`.

**Update 2026-12-18 (row 23)**: R5-game-open PARTIAL -> VERIFIED. **Totals now: 29 VERIFIED, 0 FAILED, 1 PARTIAL (R9-render), 2 OPEN (R14-window, R14-event); 32 rows in all.**

**Update 2026-12-18 (BAG_UPDATE listener)**: R14-event OPEN -> PARTIAL (stricter reading of the row's text, "on a key change and on growth": neither case was isolated). **Totals now: 29 VERIFIED, 0 FAILED, 2 PARTIAL (R9-render, R14-event), 1 OPEN (R14-window); 32 rows in all.**

**Update 2026-12-18 (row 19)**: R9-render PARTIAL -> VERIFIED. **Totals now: 30 VERIFIED, 0 FAILED, 1 PARTIAL (R14-event), 1 OPEN (R14-window); 32 rows in all.**

**Update 2026-12-18 (R14-window)**: R14-window OPEN -> VERIFIED (the `B` open-all-bags key opens the default keyring window with the bags; Bagger hides it). **Totals now: 31 VERIFIED, 0 FAILED, 1 PARTIAL (R14-event), 0 OPEN; 32 rows in all.**

**Still to close**: nothing required. R14-event was accepted as PARTIAL with its limit on 2026-12-18 and T041 is COMPLETE (see "T041 completed with R14-event accepted as PARTIAL, 2026-12-18").

**In-game rows that closed the OPEN items before the batch**: 11, 13 (R6-combat); 4, 29 (R7-timing).

**Text corrected by this audit**: R2's verified note claimed the cooldown function resolved (it was
not checked); R3's decision text now says the fallback is the active path; R7's note now says the
code never calls `ContainerFrame_UpdateCooldown`. No `Compat.lua` change: no verified result shows a
bug.

## T026 US1 in-game results, 2026-12-17 (COMPLETE 2026-12-18)

T026 is **COMPLETE (2026-12-18)**: every row of its list is PASS (see "Row 23 passed and T026 completed, 2026-12-18"). The text below is the 2026-12-17 record: only part of the US1 checklist had been run then. Nothing below is marked PASS
without evidence; rows with no evidence are NOT TESTED.

**Offline**: `luacheck .` reports 0 warnings / 0 errors in 23 files; `busted` reports 89 successes /
0 failures / 0 errors (main at 823efcf).

**`/bagger debug` agrees with T015a** (user output, client time 16:56): `Bagger client 1.60.1 (build
71427, Dec 10 2026), interface 16001`; `Bagger Compat: HasContainerAPI=true HasInstantInfo=false
HasQuestInfo=true HasBagFamily=true`; `Bagger hooks missing on this build: none reported`;
`Bagger last full refresh: n/a`. That matches R2 (C_Container present), R3 (`GetItemInfoInstant`
missing, `GetItemInfo` fallback active), R4, R5 (all nine hooks present) and R13. The `n/a` was read
before the first refresh succeeded (it crashed, see below). The refresh time **after** a successful
refresh has not been reported yet.

**Findings**
- Initial install: Lua error `attempt to index local 'countString'` in `SetItemButtonCount`.
  Mainline-style template buttons have no Count/icon/IconBorder objects: diagnostics listed only
  Cooldown and IconQuestTexture as named children, 11 unnamed Texture regions and no FontString.
  Fixed by PR #85 and PR #89 (own icon texture and count FontString). Four toc load errors for
  not-yet-written files (Classifier, Sections, Legend, Money) were fixed by placeholders in PR #87.
- After the fixes (user screenshots): `/bagger` opens one Bagger window with 42 occupied slots
  shown with icons and stack counts, an Empty area with 26 empty slots, footer `26/68`; the window
  fits on screen. Not a full-inventory test.
- Observed once: the Empty area was missing (items only, footer still 26/68) while the default
  keyring window (bag -2) was open; a later screenshot showed it again. Not reproduced, cause
  unknown, possibly transient. The keyring was a separate default window and out of scope when this was
  written (carried bags 0..`ns.Compat.MaxBag()` only); the user later asked for it to be shown in
  the combined window (R14).
- Slot art inconsistency: later screenshots showed the blue frame on some buttons only, empty slots
  included, so specialty dimming could not be judged. Decision (R6, issue #158): a Bagger-owned frame on
  every slot and the template's frame art suppressed; to be re-checked in game. Earlier observation: every button, including empty slots, shows the template's blue frame; two icons
  show no frame. Cosmetic, not a blocker; the category marking arrives with T033 (since replaced by corner brackets, see R8).
- Risk (known gap from T025 review): `ItemButtons.Init` returns early in combat, so after a
  `/reload` in combat the pool stays empty until a later out-of-combat refresh. Relevant to row 13
  and to a combat `/reload`.

**US1 rows (quickstart §4)**

| Row | Scenario | Status | Evidence / what is missing |
|---|---|---|---|
| 1 | Login, `/reload` | PASS | 2026-12-18 batch, user statement via row 21 only: "ok" (h) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Window loads after the fixes; the user reported no further Lua errors. |
| 2 | Bag key, open-all key, bag slots | PASS | 2026-12-18 batch, user statement "ok" (c) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Opening via `/bagger` shown. Bag key, open-all key and bag-slot clicks not reported. |
| 3 | Escape / bag key closes | NOT TESTED | |
| 4 | Fill every slot; `/bagger debug` | PASS | 2026-12-18: footer `0/76` on a full inventory (free = 0/N), the window fits on screen, last full refresh 3.69 ms (< 50 ms, user-confirmed full inventory), and the user accepted that the 84 visible slots are 76 ordinary + 8 keyring slots ("Yes, accept it"). Limit: "every item shown once" rests on the slot reconciliation and that acceptance, not on an item-by-item check (see "Row 4 accepted as PASS, 2026-12-18"). Earlier: 42 items + 26 empty shown, footer 26/68, fits on screen. |
| 11 | Use potion/food in combat | PASS | 2026-12-18 (ruRU client 1.60.1 build 71542, addon on current main): user statements only, no screenshot. After the `/bagger debug` reading in combat ("In combat, no errors"), asked whether right-clicking a potion or food used it with any "action blocked" or Lua error, the user answered "Both worked": the item was used, no error. Limits: the exact item, the number of tries and the fight were not described. |
| 13 | Open bags in combat | PASS | 2026-12-18 (ruRU client 1.60.1 build 71542, addon on current main): user statements only, no screenshot. Asked whether the Bagger window opened and the items were usable, the user answered "Both worked". Limits as row 11. The combat `/reload` risk above (pool empty after a `/reload` in combat) was not run and stays open. |
| 15 | Mail, trade, bank | NOT TESTED | |
| 16 | Shift-click link; split stack | NOT TESTED | |
| 17 | Swap a bag (out of combat) | NOT TESTED | |
| 18 | Move window, `/reload`, other character | NOT TESTED | |
| 21 | Other addons disabled, repeat 1-4 | NOT TESTED | |
| 22 | Game opens/closes bags at vendor, mail, bank, AH, trade | PASS | 2026-12-18 batch, user statement "works" (b) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: If it fails, the bare `OpenAllBags()` question must be raised. |
| 23 | Bag key, then vendor and leave | PASS | 2026-12-18 user statement in chat, "Stayed open" (see "Row 23 passed and T026 completed, 2026-12-18"). Limits: vendor and other windows not itemised, no screenshot. |
| 24 | Specialty bag empty slots dimmed; count | NOT TESTED | |

**Still to run in game** (updated 2026-12-18): none. Rows 1, 2, 3, 4, 15, 16, 17, 18, 21, 22, 23, 24 are PASS (row 4 on the user's acceptance of the keyring slot reconciliation, row 23 on "Stayed open"; the others on the 2026-12-18 batch statements). **T026 is COMPLETE.** (The older per-row notes above this line are the 2026-12-17 state.)

## T036 US2 in-game results, 2026-12-17 (COMPLETE 2026-12-18)

T036 is **COMPLETE (2026-12-18)**: rows 5-10, 12 and 20 are all PASS (row 12 on the user's "All correct", see "Row 12 passed and T036 completed, 2026-12-18"). The text below is the 2026-12-17 record, from the user's screenshots; the table has the current status. The
rows use the CURRENT quickstart §4 wording (corner brackets, group toggle, no headers).

**Offline** (main at 57ec0a7): `luacheck .` reports 0 warnings / 0 errors in 25 files; `busted`
reports 173 successes / 0 failures / 0 errors.

**Evidence** (screenshots, client 1.60.1 build 71427, ruRU)
- Earlier build with section headers (before T048): the window showed coloured Russian headers
  Предметы заданий (Quest items), Экипировка (Equipment), Расходуемые (Consumables), Ремесло
  (Crafting), Разное (Miscellaneous), then Пусто (Empty). Items were grouped under their headers;
  footer 25/76. The headers have since been removed by the user's decision in T048.
- Current build, flat layout: items in one flow with coloured corner brackets by category (yellow
  quest, teal equipment, pink consumables, tan crafting, grey-blue miscellaneous); empty slots show
  the default dark empty-slot art; footer 25/76.
- Current build, group toggle on: the categories sit on their own rows (no headers), brackets
  coloured, Empty area at the bottom, footer 25/76.
- The `?` legend button is present in the title bar; the legend panel itself has NOT been opened or
  reported yet.
- No Junk group has been seen (the bags apparently hold no grey items), so row 6 is untested.

**Follow-up bugs found during the review and fixed**: the 3 px stripe was replaced by corner
brackets (PR #105, issue #104); empty slots were invisible when the template art is absent
(PR #103, issue #102).

**US2 rows (quickstart §4)**

| Row | Scenario | Status | Evidence / what is missing |
|---|---|---|---|
| 5 | 3+ items of each category; correct group and bracket colour | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Grouping and colours visible in the screenshots (headers build, flat, group toggle). The user did not count items, so the 95% criterion and each item's category (class/subclass) are unchecked. |
| 6 | Grey-quality weapon lands in Junk | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: No grey items in the bags; no Junk group seen. |
| 7 | Quest-starter item of a non-quest class | PASS | PASS per the T045 table (2026-12-18 batch, user statement "ok"; see "Checklist batch results, 2026-12-18"; limits there) |
| 8 | Hover items: tooltip, icon, count, cooldown | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Icons and counts are visible in screenshots, but tooltips and cooldowns were not reported. |
| 9 | Click `?`: legend lists six categories and the specialty-slot row | PASS | PASS per the T045 table (legend panel screenshot 2026-12-18). Earlier: Button seen in the title bar; the panel was not opened. |
| 10 | Empty one category, then loot one | PASS | PASS per the T045 table (2026-12-18 batch, user statement "ok"; see "Checklist batch results, 2026-12-18"; limits there) |
| 12 | Loot during combat | PASS | 2026-12-18 user statements in chat (ruRU 1.60.1 build 71542, no screenshot): the item taken in combat appeared in the window within about 1-2 seconds ("in combat taken item appears in bag in 1-2 seconds"); asked whether the stack count was correct, whether it had the right category-colour bracket, and whether after combat ended it sat in its category's place with no gap, leftover or error, the user answered "All correct". Limits: no screenshot; the item and the fight were not described; the optional after-combat `/bagger debug` reading and the combat `/reload` pool gap were not run (see "Row 12 passed and T036 completed, 2026-12-18") |
| 20 | Fresh login with an uncached item | PASS | PASS per the T045 table (2026-12-18 batch, user statement "ok"; see "Checklist batch results, 2026-12-18"; limits there) |

**Still to run in game** (updated 2026-12-18): none. Rows 5-10, 12 and 20 are PASS. **T036 is COMPLETE.**

## T060 pinned Hearthstone and keyring in-game results, 2026-12-17 (COMPLETE 2026-12-18)

**T060 is COMPLETE (2026-12-18)**: rows 30-37 and the re-runs 5, 9, 24, 25, 26 are all PASS after the user's batch statements (see "Checklist batch results, 2026-12-18"; the limits are listed there). The table below shows each row's current status with its earlier evidence. The R14 item still open (`BAG_UPDATE` for bag `-1`, isolated case; the window question was closed 2026-12-18 by the `B` route) is a follow-up, not a failure; no item FAILED. The text that follows was written before the batch.

**Offline** (main at 03ea8ff, after PRs #131-#139): `luacheck .` reports 0 warnings / 0 errors in
26 files; `busted` reports 225 successes / 0 failures / 0 errors. The CHANGELOG entries added by
T059 (Hearthstone first, keyring as specialty slots, default keyring window no longer shown) match
the shipped behaviour as far as it is verified; they were not changed.

**Evidence**: one screenshot of the Bagger window, client 1.60.1 build 71427, ruRU, after PRs
#131-#139 were merged, default flat layout (group toggle off).
- (a) What appears to be the Hearthstone icon is the first slot at the top-left of the grid. The
  user did not state that it is the Hearthstone; it only looks like it.
- (b) Five keys (red, purple and others) appear after all items of the carried bags, at the end of
  the item block, in bag order, before the Empty area.
- (c) The Empty area holds 28 empty slots (25 general-purpose + the 3 empty keyring slots;
  `GetKeyRingSize()` = 8 with 5 keys). The last three look darker (dimmed) than the others.
- (d) The footer reads 25/76, unchanged from before the keyring was added: the keyring slots are
  not counted.
- (e) A bright blue glow (probably the template's "new item" art) shows on a block of item slots.
  Cosmetic; no Bagger bug known.
- (f) The category corner brackets are visible.

**Already verified earlier** (T053, R14, same client): keyring bag `-1`, `KEYRING_CONTAINER` = `-1`,
API slot count 32 but `GetKeyRingSize()` = 8, bag family 0, `ToggleKeyRing` does not exist,
`ContainerFrame2` has bag ID -1. See R14 "Verified in game".

**Rows (quickstart §4)**

| Row | Scenario | Status | Evidence / what is missing |
|---|---|---|---|
| 30 | Hearthstone first, flat layout | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: An icon that looks like the Hearthstone is the first slot (a). Not confirmed that it is the Hearthstone, nor that it is absent from Miscellaneous, nor its bracket colour; the Quest group following without a break was not reported. |
| 31 | Hearthstone, separate groups on | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Flat layout only in the first screenshot. 2026-12-18 screenshot (separate groups on): the Hearthstone sits alone on the first row and the first category group starts on the next row. Bracket colour not confirmed as Miscellaneous; moving it is row 32 (untested). |
| 32 | Move the Hearthstone, `/reload` | NOT TESTED | |
| 33 | Keys after the carried items, Miscellaneous bracket | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Five keys sit after all carried items, in bag order, with brackets visible (b, f). The bracket colour was not confirmed to be the Miscellaneous colour. 2026-12-18 (separated layout): keys at the end of the Miscellaneous group; colour still unconfirmed. |
| 34 | Empty keyring slots dimmed and last; footer excludes them; 0/N when general slots are full | PASS | 3 empty keyring slots look dimmed and are last in the Empty area (c); footer 25/76 does not count the keyring (d). 2026-12-18: again dimmer and last, footer 26/76; slot-frame screenshot: dimming now distinguishable. 2026-12-18 full-inventory screenshot: footer `0/76`, last three slots darker and last (see "Full inventory results, 2026-12-18"); the 0/N case is now seen. Limit: the "dimmed" judgement is visual. |
| 35 | Keyring key/button opens `BaggerFrame`, no default keyring window | PASS | 2026-12-18 batch "ok"; the control is the open-all-bags key `B`, which opens the default keyring window with the bags and Bagger hides it (user's words, see "Keyring window result (R14-window), 2026-12-18") |
| 36 | Right-click a key, in and out of combat | NOT TESTED | |
| 37 | `/bagger debug` prints keyring bag ID and size | PASS | 2026-12-18 12:29:27: `Bagger keyring bag: -1, slots: 8` (see "/bagger debug output, 2026-12-18") |
| 5 (re-run) | 3+ items of each category, brackets | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: Brackets visible (f), but no per-category count. |
| 9 (re-run) | `?` legend | PASS | PASS per the T045 table (legend panel screenshot 2026-12-18). Earlier: 2026-12-18: tooltip "Легенда" only, see "Tooltip screenshots, 2026-12-18"; panel not seen |
| 24 (re-run) | Specialty bag empties dimmed, footer 0/N when full | PASS | 2026-12-18 batch, user statement "ok" (f) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: The keyring case is covered by row 34 only. |
| 25 (re-run) | Fresh character: no names, continuous grid, `G` button | NOT TESTED | |
| 26 (re-run) | `G` button toggles groups, tooltip | PASS | 2026-12-18, see "Row 26 and 27 evidence": separated layout (screenshot), ON tooltip "Раздельные группы: вкл" and OFF tooltip "Раздельные группы: выкл", click back to the continuous grid (user words); the highlight after turning off is mouse-over only (user: "Only on hover"). Limit: the highlight staying while ON is judged from the screenshot (button drawn red/active), not from a user statement |

**Still VERIFY IN-GAME (R14), open after the 2026-12-18 batch: only the second bullet (a follow-up, not a failure); the third was closed by rows 35/36 "ok" (R14-setid), the first by the `B` route (R14-window, 2026-12-18).**
- ~~How the game opens the default keyring window (bag bar button, key binding, which function;
  `ToggleKeyRing` does not exist), and that Bagger hides it (row 35).~~ Closed 2026-12-18: `B` (open all bags)
  opens it with the bags; Bagger hides it.
- Whether `BAG_UPDATE` fires with bag `-1` when a key is added or removed, and when the keyring
  grows past its current size. (2026-12-18: it fires with bag `-1` in a multi-bag burst; the stand-alone
  key case and growth are still not isolated, R14-event PARTIAL.)
- Whether `SetID(-1)` works on an item button holder: right-click on a key (row 36).

**Still to run in game**: nothing for T060 (all rows PASS 2026-12-18). Follow-up: R14-event (R14-window closed 2026-12-18).

## T039 US3 gold display in-game results, 2026-12-17 (COMPLETE 2026-12-18)

T039 is **COMPLETE (2026-12-18)**: rows 14 and 19 are PASS (row 14 since PR #168, row 19 see "Row 19 passed and T039 completed, 2026-12-18" below), and `luacheck .` and `busted` are clean. It was started with no in-game evidence; the sections below keep that history.

**Implemented and merged**
- PR #141 (T037): `UI/Money.lua` embeds a `SmallMoneyFrameTemplate` frame (`BaggerMoneyFrame`) at
  the right end of the footer, with a plain-text fallback formatted by `Logic/Money.lua`.
  `UI.MIN_WIDTH` was raised from 200 to 320 as an **estimate** for six-figure gold next to the
  free-slot text.
- PR #142 (T038): login step `Money.Init`; the `PLAYER_MONEY` handler calls `UpdateMoney()` only;
  `OnShow` also updates the money.

**Offline** (main at b61db24, after PRs #141 and #142): `luacheck .` reports 0 warnings / 0 errors in
28 files; `busted` reports 233 successes / 0 failures / 0 errors.

**Rows (quickstart §4)**

| Row | Scenario | Status | Evidence / what is missing |
|---|---|---|---|
| 14 | Vendor: right-click to sell; buy something | PASS | 2026-12-18 batch, user statement "gold is changing" (a) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: 2026-12-17 (see "Anywhere rows, first results"): the money display renders at the footer's right end (`32` gold, `21` silver, `59` copper, coin icons). Not tested: the update after a sale or purchase and the match with the default UI. |
| 19 | Character with 0 money / large gold | PASS | 2026-12-18, user's words in chat, asked whether a character with no money shows `0c` in the footer and whether six figures of gold or more are shown in full, readable and clear of the free/total text: "Zero money shows 0c, large gold is readable". Zero money shows `0c`; a large amount of gold is shown readably. Limits: the exact amount of "large gold" (whether it reached six figures) and whether it stayed clear of the `free/total` text were not itemised beyond "readable"; no screenshot. Earlier: 2026-12-17: readable at width 320, no overlap with `26/76`, 32 gold only (see "Row 19 passed and T039 completed, 2026-12-18"). |

**Seen 2026-12-18** (row 26/27 screenshot, separated layout): the money display again renders as `32` gold, `21` silver, `59` copper with coin icons at the footer's right. Rows 14 and 19 were still PARTIAL then (no vendor update, no zero or six-figure money); both are PASS now.

**Seen 2026-12-17** (first anywhere results): `BaggerMoneyFrame` renders at the bottom right of the
footer with coin icons (32g 21s 59c, readable, no overlap with `26/76`); `MoneyFrame_SetType` and
`MoneyFrame_Update` are functions.

**Still VERIFY IN-GAME (R9)**, open:
- ~~Money updates at a vendor (sell and buy)~~: done 2026-12-18 ("gold is changing"); the match with the default UI was not stated.
- ~~Zero money shows `0c`~~: done 2026-12-18 ("Zero money shows 0c").
- ~~Large gold readable~~: done 2026-12-18 ("large gold is readable"); limits: the exact amount (six figures?) and the clearance from the `free/total` text were not itemised.

**Optional one-line diagnostics** (one command per line, each under 255 characters), for quickstart
§3 if useful:

```
/run print(type(MoneyFrame_SetType), type(MoneyFrame_Update), BaggerMoneyFrame ~= nil, BaggerMoneyFrame and BaggerMoneyFrame:IsShown())
/run print(GetMoney())
```

**Still to run in game**: nothing for T039 (rows 14 and 19 PASS 2026-12-18). Nothing blocks T039.

### Row 19 passed and T039 completed, 2026-12-18

Evidence: the user's own words in chat, asked whether a character with no money shows `0c` in the footer and whether six figures of gold or more are shown in full, readable and clear of the free/total text: "Zero money shows 0c, large gold is readable". Row 19 is PASS: zero money shows `0c`; a large amount of gold is shown readably. Limits: the exact amount of "large gold" (whether it reached six figures) and whether it stayed clear of the `free/total` text were not itemised beyond "readable"; no screenshot. T039 is complete: row 14 PASS (PR #168), row 19 PASS, `luacheck .` and `busted` clean. T045 counts: PASS 35, PARTIAL 0, NOT TESTED 2 (rows 28, 29). T041 audit: R9-render PARTIAL -> VERIFIED; totals 30 VERIFIED, 0 FAILED, 1 PARTIAL (R14-event), 1 OPEN (R14-window); 32 rows.



## In-game result 2026-12-17: carried-bag range includes the reagent bag slot

`/run print(NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS, C_Container.GetContainerNumSlots(5))` printed
`4 1 8`: this client has a fifth carried bag slot (bag 5, the reagent bag slot) holding the
8-slot Woolen Bag, and its default `ContainerFrame6` reported `GetBagID() == GetID() == 5`. The
original range 0..`NUM_BAG_SLOTS` skipped it. The upper bound is now `ns.Compat.MaxBag()` =
`NUM_BAG_SLOTS + (NUM_REAGENTBAG_SLOTS or 0)`, shared by Inventory, the item-button pool and the
bag hooks. The keyring is bag -1 on this client (shown since the 2026-12-17 amendment, R14, through `ns.Compat.KeyringBag()`, not through this range) and bank bags stay above the range: untouched.

## T042 performance pass, 2026-12-17 (COMPLETE 2026-12-18)

Status: the **static audit is done** (below). The **50 ms measurement (SC-002) is partly
measured**: the first `/bagger debug` output read `last full refresh: n/a`; on 2026-12-18 values of
14.69 ms (12:29), 7.45 ms (12:46, after a `/reload`) and 3.04 ms (12:52, inventory state not stated)
were read, none on a confirmed full inventory, and then **3.69 ms (13:05:11) on a full inventory
(0/76), one reading** (see "Full inventory results, 2026-12-18"). The "under 50 ms on a full
inventory" criterion is therefore **met by one reading**. A burst-loot reading of **6.17 ms
(13:23:21)** followed (see "Burst-loot reading, 2026-12-18"), so the burst-loot criterion is **met by
one reading** too. An **in-combat reading** followed (13:25:33: `last full refresh` stayed 6.17 ms, no
error; see "In-combat reading, 2026-12-18"). With the static audit (no `OnUpdate` except the
self-removing fallback, cosmetic events never re-layout, no problems found, no code change) and the
measured values (3.69 ms on a full inventory, 6.17 ms after a burst, under 50 ms), T042's own
acceptance is met: **T042 is ticked in `tasks.md`** (issue #51 closes with its PR).

### Static audit

| Item | File:line | Verdict |
|---|---|---|
| `OnUpdate` use: one-frame fallback frame, script removes itself before calling `Flush` | `Inventory.lua:215-216` | OK. Only when `C_Timer.After` is missing (`:211`) *and* `BAG_UPDATE_DELAYED` is rejected (`:331-333`); the only `OnUpdate` in the addon |
| Any other `OnUpdate` in `Core.lua`, `Inventory.lua`, `UI/*.lua`, `Logic/*` | grep `OnUpdate` | None |
| `C_Timer.After(0, Inventory.Flush)`: coalesced by `flushScheduled` | `Inventory.lua:211-212` | OK; fallback path only |
| `C_Timer.After(0, ...)` re-check after a default container's `OnShow` (bag ID may be set just after Show) | `UI/Frame.lua:264-266` | OK: one closure per default-frame show, not per slot, no layout |
| `BAG_UPDATE` bursts | `Inventory.lua:274-278`, `:279-280` | OK: `BAG_UPDATE` only sets `dirty[bag]`; one `Flush` per `BAG_UPDATE_DELAYED` rescans the dirty bags and requests **one** `UI:Refresh`. So one full refresh per loot burst, not per item |
| `ITEM_LOCK_CHANGED` handler | `Inventory.lua:281-298` | OK: re-reads the one slot, `RefreshButtons` (icon/lock only). Full re-layout only if `classify` changed the category (unlock after a drag that changed the item), and a locked slot keeps its category |
| `BAG_UPDATE_COOLDOWN` handler | `Inventory.lua:281-283`, `:298` | OK: no layout, `RefreshButtons` only. Note: the event has no slot, so it re-reads every slot (see Observations) |
| `PLAYER_MONEY` handler | `Core.lua:88`, `:95-98` | OK: `UpdateMoney` only, never a layout |
| `GET_ITEM_INFO_RECEIVED` | `Inventory.lua:253-271` | OK: layout only when a pending slot's category actually changed |
| `QUEST_ACCEPTED` / `QUEST_REMOVED` | `Inventory.lua:301-306` | OK (rare, not cosmetic): marks all bags dirty, one flush, one re-layout |
| Combat | `Inventory.lua:169-180`, `UI/Frame.lua:483-488` | OK: scan still runs, layout is deferred to `PLAYER_REGEN_ENABLED`, buttons get cosmetic updates only |
| Per-refresh allocations in `Group`/`Compute` | `Logic/Layout.lua:96`, `:148-202` | Acceptable: one small table per slot position, per section; none cached between refreshes, so nothing grows |
| Per-scan allocations in `ScanBag` | `Inventory.lua:91`, `Compat.lua:175-186` | Acceptable: one facts table per **occupied** slot per dirty-bag scan (needed data); `BagSlot` records are reused (`:86-89`) |
| `orderedBags()` builds a 7-element table per call | `Inventory.lua:36-46` | Negligible: a few calls per refresh, not per slot |
| Caches | `Frame.lua:397` (`placed`), `Frame.lua:254` (`watched`), `ItemButtons.lua:14-16` | Bounded by slot count / default frame count; buttons are pooled (`Acquire`/`Release`, `ItemButtons.lua:96-133`), textures are created once per button (`backgroundOf`, `overlayOf`, `bracketsOf`, `ownIconOf` create on first use) |
| Repeated item calls per slot | `Compat.GetSlotFacts` (`Compat.lua:160`) | One facts read per slot per scan; `ItemButtons.Update` uses the stored facts and adds one `GetContainerItemCooldown` per slot. No `GetItemInfo` call in any per-refresh path beyond `readClass` inside `GetSlotFacts` |
| `ns.UI.lastRefreshMs` | `UI/Frame.lua:489-495`, printed at `Core.lua:66-67` | Set around the whole `layoutAll` + footer update with `debugprofilestop()`; printed as `%.2f ms` |

**Fixes made: none.** No real problem found; no code changed, so no spec added.

### Observations (no change made)

- `lastRefreshMs` stays `n/a` after a refresh in these cases: the refresh ran in combat (the
  combat branch returns before the timer), `debugprofilestop` is missing, `UI:Refresh` ran before
  the frame was built, or `layoutAll` raised an error (the value is written only after it
  returns). It is the **last out-of-combat** full refresh.
- The first refresh after login also creates the pooled buttons (`createButton`), so it is
  slower than a steady-state refresh. The first value after a reload is not the number to judge:
  trigger further refreshes (move an item, loot) and read again.
- `BAG_UPDATE_COOLDOWN` with no bag argument re-reads facts for all slots (up to 76 `GetSlotFacts`
  calls) and updates every button. It never re-lays out, so it does not affect SC-002; if it shows
  up as a hitch during heavy cooldown activity, restrict it to `GetCooldown` + `ItemButtons.Update`.
- At the end of combat both `Inventory.lua:307-313` and `UI.OnRegenEnabled` (`UI/Frame.lua:499-509`)
  may call `UI:Refresh`; at most one extra re-layout per combat, and only when both flags are set.

### Measurement: first values, not on a full inventory (2026-12-18)

`/bagger debug` 2026-12-18 12:29:27 (build 71542): `last full refresh: 14.69 ms`. Under 50 ms, but
taken with 26 of 76 slots free (about 50 occupied; whether the window was open and how many
refreshes had run was not stated). The criterion "under 50 ms on a full inventory" is **not
closed**: the full-inventory, burst-loot and in-combat measurements are still open, so T042 and rows
4 and 29 stay PARTIAL / NOT TESTED.

Second value, `/bagger debug` 2026-12-18 12:46:41 (current main, 2fe2b4e): `last full refresh: 7.45
ms`. Also under 50 ms and also **not** a full-inventory measurement (the latest screenshot footer
read 26 free of 76; the user did not state the inventory state at this time). It was taken after a
`/reload`, and the first refresh after a reload also creates the pooled buttons, so it is not a
steady-state reading either. Both values (14.69 ms at 12:29, 7.45 ms at 12:46) are recorded; neither
closes the criterion. A third value, `3.04 ms` at 12:52:10, was sent in chat with the inventory
state unstated; it is context only. The full-inventory reading came later the same day: see "Full
inventory results, 2026-12-18" (3.69 ms, user-confirmed full inventory). Still to measure: a
in-combat reading (the burst-loot reading, 6.17 ms, is recorded below).

### Burst-loot reading, 2026-12-18

`/bagger debug` pasted by the user at 13:23:21 (client time), ruRU client 1.60.1 build 71542,
addon on current main:

```
Bagger client 1.60.1 (build 71542, Dec 16 2026), interface 16001
Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true
Bagger keyring bag: -1, slots: 8
Bagger hooks missing on this build: ToggleKeyRing
Bagger empty slot art: bags-item-slot64
Bagger slot frame: normal texture none, Bagger frame shown true (BaggerItemButton224)
Bagger last full refresh: 6.17 ms
```

The user answered "1" to "which reading is this?" (1 burst-loot right after looting several items
quickly / 2 in combat / 3 after combat / 4 neither).

**Recorded: the burst-loot reading is 6.17 ms (under the 50 ms limit), one reading, taken right after
looting several items quickly. T042's burst-loot criterion is MET by this one reading.** Limits: the
item count and the burst duration were not stated, so the burst is unquantified, and the number of
`BAG_UPDATE` events in it was not measured. The value is the *last* full refresh, i.e. the flush
after the burst's `BAG_UPDATE_DELAYED`, which is consistent with the batching found in the static
audit (one refresh per burst), but that is not proven by this single number. The other readings
(14.69, 7.45, 3.04, 3.69 ms) are context. **Still open for T042: the in-combat reading.** T042
stays unticked, issue #51 open; row 4 stays as recorded.

### In-combat reading, 2026-12-18

`/bagger debug` pasted by the user at 13:25:33 (client time, build 71542, addon on current main):

```
Bagger client 1.60.1 (build 71542, Dec 16 2026), interface 16001
Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true
Bagger keyring bag: -1, slots: 8
Bagger hooks missing on this build: ToggleKeyRing
Bagger empty slot art: bags-item-slot64
Bagger slot frame: normal texture none, Bagger frame shown true (BaggerItemButton224)
Bagger last full refresh: 6.17 ms
```

Asked whether the window was open in combat, the user said: "In combat, no errors".

**Recorded:** with the window open in combat, `last full refresh` stayed `6.17 ms`, identical to the
13:23:21 burst-loot reading, so no new full refresh or layout ran during combat. That is the designed
behaviour (the layout is deferred to `PLAYER_REGEN_ENABLED`, FR-014a; `lastRefreshMs` keeps the last
out-of-combat value). No Lua error and no "action blocked" message appeared.

**Limits:** the user did not say what they did in combat (opened bags, used an item, looted), so
quickstart rows 11, 12 and 13 stayed NOT TESTED at this point (row 12 later became PARTIAL, see "Row 12 partial result, 2026-12-18"); the user's later answer "Both worked" (rows 11 and 13 PASS, see "Rows 11 and 13 results, 2026-12-18") ties this reading to the combat use of an item and the opening of the window, row 12 (loot in combat) stays NOT TESTED. The after-combat reading (does the
value change once the fight ends) was not provided, and the fight's length is unknown.

**T042 completion:** T042's text asks for the static audit (done, no problems), no `OnUpdate` except
the self-removing fallback (confirmed), cosmetic events never re-layout (confirmed) and a measured
last full refresh under 50 ms on a full inventory (3.69 ms), recorded here. All met; the burst-loot
(6.17 ms) and in-combat readings are extra. The after-combat reading is not part of T042's text.
Optional extra under rows 11-13: the after-combat `/bagger debug` reading is no longer needed for row 12 (PASS, 2026-12-18).

## T045 full quickstart validation, 2026-12-17 (COMPLETE 2026-12-18)

T045 is **COMPLETE** (2026-12-18, see "Row 29 passed and T045 completed, 2026-12-18"; the text below is the history). It was started on the user's request, and was not complete at that time: The offline checks were run for
real (main at ed770cf, after PR #148); every in-game row below carries over the status recorded in
the earlier sections (T026, T036, T060, T039, T042, T041 audit) and **none was upgraded**. There is
no new in-game evidence in this section. The task stays unticked in `tasks.md` and issue #54 stays
open ("In progress") until the user has run the rows listed at the end.

### Offline checks (quickstart §1 and the constitution's mechanical gates)

| Check | Command or method | Result | Verdict |
|---|---|---|---|
| luacheck | `luacheck .` | 0 warnings / 0 errors in 28 files | PASS |
| busted | `busted` | 233 successes / 0 failures / 0 errors / 0 pending | PASS |
| FR-006 / Principle III: no addon-originated item action | the grep from tasks.md, exactly as written (`UseContainerItem\|PickupContainerItem\|SplitContainerItem\|DeleteCursorItem\|EquipItemByName\|UseItemByName\|SendMail\|PickupMerchantItem`, `--include=*.lua`, excluding specs, tests, .claude, .specify) | No output, exit code 1 (no matches) | PASS |
| Principle V globals | grep for `CreateFrame(` with a name, `_G`, `SLASH_`, `SlashCmdList`, `UISpecialFrames`, `BaggerDB` assignments, compared with `.luacheckrc` `globals` | Defined: `BaggerFrame` (`UI/Frame.lua:90`), `BaggerDB` (SavedVariables, `Core.lua:94`), `SLASH_BAGGER1` (`Core.lua:110`). Game-required names: `BaggerItemButtonN` (`UI/ItemButtons.lua:54`, the template derives its children from the name) and `BaggerMoneyFrame` (`UI/Money.lua:41`, `SmallMoneyFrameTemplate`). Writes into game tables: `SlashCmdList.BAGGER` (`Core.lua:111`), `tinsert(UISpecialFrames, "BaggerFrame")` (`UI/Frame.lua:142`). Item-button holders are anonymous. `.luacheckrc` allows exactly `BaggerFrame`, `BaggerDB`, `SLASH_BAGGER1`, `SlashCmdList`, `UISpecialFrames` (the two frame names above are created by name, not assigned, so luacheck does not see them). Everything else is local or on `ns` | PASS |
| Combat safety of frame calls | grep `SetPoint\|Show\|Hide\|SetParent\|ClearAllPoints\|SetSize\|SetScale` in `UI/`, then read each guard | Guarded by `InCombatLockdown` (directly or through `inCombat()`): `setVisible` (`UI/Frame.lua:179-186`, defers to `PLAYER_REGEN_ENABLED`), `RestorePosition` (`UI/Frame.lua:353-360`), hiding a default container (`hideIfDefaultBag` via `Hooks.ShouldHideDefault(..., inCombat(), ...)`, `UI/Frame.lua:231-239`), `layoutAll` which holds every button `ClearAllPoints`/`SetPoint`/`Show` and `SetSize`/`SetScale` (`UI/Frame.lua:440-442`, `:471-474`) and is only reached from `UI:Refresh` after its combat early-return (`:490`), `ItemButtons.Init`/`SetHolderParent`/`Acquire`/`Release` (`UI/ItemButtons.lua:63`, `:81`, `:106`, `:123`). Cosmetic only (textures, FontStrings, brackets, GameTooltip): `UI/ItemButtons.lua:203-468`, `Frame.lua:44-69`. Own non-secure frames with no combat restriction: legend panel (`UI/Legend.lua`) and money anchor (`UI/Money.lua:44-51`). Whether the window frame really is unprotected in combat is the game's answer (`IsProtected()` false in T015a) | PASS offline; combat behaviour itself: rows 11 and 13 PASS (2026-12-18), row 12 PASS (2026-12-18), row 28 PASS (2026-12-18), row 36 PASS (2026-12-18) |
| No `OnUpdate` except the self-removing fallback | `grep -rn OnUpdate` (T042 audit) | Only `Inventory.lua:215-216`: one-frame fallback that clears its own script first | PASS |
| No third-party libraries | file list of `git ls-files` outside specs/tests, `.toc` entries | No `Libs/` folder, no `.xml`, no library names; the `.toc` lists only Bagger's own files | PASS |
| Build differences only in `ns.Compat` | grep `C_Container\|GetContainerItemInfo\|GetItemInfoInstant\|GetKeyRingSize\|KEYRING_CONTAINER` over all addon Lua files except `Compat.lua` | No matches outside `Compat.lua` | PASS |
| User-facing strings go through `ns.L` | grep `SetText(`, `SetFormattedText`, `AddLine(` and `print(` in `Core.lua`, `Inventory.lua`, `UI/` | Every `SetText` in UI takes `ns.L.*`, a count or a formatted money amount. The only `print(` is `say()` (`Core.lua:9`); all `/bagger debug` lines, the login-step failure line and the `/bagger [debug]` usage line are plain English, which is allowed by the T014 decision (diagnostics, not UI) | PASS |
| Locale key sets | compare keys of `Locale/enUS.lua` with `Locale/ruRU.lua` | enUS 14 keys, ruRU 13. The only difference is `TITLE` (`"Bagger"`, the addon's name): ruRU does not override it, so it falls back to the enUS value on purpose. The other 13 keys (six `CAT_*`, `FREE_SLOTS`, `LEGEND`, `SPECIALTY_SLOT`, `GROUPS_BUTTON`, `GROUPS`, `GROUPS_ON`, `GROUPS_OFF`) exist in both | PASS (`TITLE` intentionally untranslated) |
| SavedVariables schema | `contracts/saved-variables.md` against `Logic/DB.lua` | Both say version 2 (`DB.lua:8` `VERSION = 2`); per-character `separateGroups` boolean, absent = off, malformed value dropped (`DB.lua:33-37`, `:68-70`); v1 to v2 step documented | PASS |

**Violations found: none. No code changed, so no spec or fix commit.**

### Row 28 passed, 2026-12-18

Evidence: the user's own words in chat, answering four questions about clicking the `Г` button in combat with the window open (1. any "action blocked" or Lua error? 2. did the button highlight change at once? 3. did the layout stay the same during combat and change when combat ended? 4. could you still use items meanwhile?): "All ok". Row 28 is PASS on that statement (FR-017, FR-014a). Limits: no screenshot; the fight, the number of clicks and the items used were not described. T045 counts: PASS 36, PARTIAL 0, NOT TESTED 1 (row 29). T045 stays blocked by row 29 and the R14 items; T041 by R14-window and the isolated R14-event case. No task ticked; issues #54 and #50 stay open.

### Quickstart §4 rows (rows 1-37; no later rows exist)

Status values are copied from the earlier sections, then updated on 2026-12-18 from the batch statements ("Checklist batch results, 2026-12-18"). PASS: 37 (counts line below). PARTIAL: 0. NOT TESTED: 0. The older notes below this sentence describe the state before the batch. Rows 9 and 25 got tooltip-screenshot notes on 2026-12-18 (see "Tooltip screenshots, 2026-12-18"). Rows 2, 14, 19 and 25
were updated on 2026-12-17 from the first anywhere results; rows 26, 31, 33 and 34 on 2026-12-18 from
the row 26/27 screenshot (see "Row 26 and 27 evidence, 2026-12-18"); rows 4 and 34 again on 2026-12-18
from the full-inventory screenshot and debug output (see "Full inventory results, 2026-12-18"); the rest carry over unchanged.

| Row | Scenario | Status | Evidence |
|---|---|---|---|
| 1 | Login, `/reload`: no Lua errors, window closed | PASS | 2026-12-18 batch, user statement via row 21 only: "ok" (h) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026: loads after the fixes, no further Lua errors reported |
| 2 | Bag key, open-all key, bag slots: one Bagger window | PASS | 2026-12-18 batch, user statement "ok" (c) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026: opened via `/bagger` only; 2026-12-17 screenshot: no default bag frame next to the window; the key presses and slot clicks were not reported |
| 3 | Escape / bag key closes the window | PASS | 2026-12-18 batch, user statement "ok" (c) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026 |
| 4 | Fill every slot, `/bagger debug`: fits, free 0/N, refresh < 50 ms | PASS | T026: 42 items + 26 empty shown, footer 26/68, fits on screen; not full. 2026-12-18: `last full refresh: 14.69 ms` with 26 of 76 free (about 50 occupied): under 50 ms but not a full inventory, so not closed. 12:46: `7.45 ms` (after a `/reload`, inventory state not stated): also under 50 ms, also not a full inventory. 2026-12-18 13:05:11, full inventory (user: "Yes, it was full"), footer `0/76`: `last full refresh: 3.69 ms` (one reading), window fits on screen (screenshot), free = 0/76: all three parts met. Was PARTIAL only because the screenshot shows 84 slots, not 76: 76 general-purpose + 8 keyring slots (5 keys + 3 empty) = 84. 2026-12-18, user's words in chat, asked "Do you accept the keyring explanation for the 84 slots (76 ordinary plus the keyring's 8)?": "Yes, accept it" -> PASS. Limit: "every item shown once" rests on this slot reconciliation and the user's acceptance, not on an item-by-item comparison with the bag contents (see "Full inventory results, 2026-12-18" and "Row 4 accepted as PASS, 2026-12-18") |
| 5 | 3+ items of each category, right group and bracket colour, 95% | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T036: grouping and bracket colours visible in screenshots; items not counted, class/subclass unchecked (T060 re-run: NOT TESTED) |
| 6 | Grey weapon lands in Junk | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T036: no grey items in the bags |
| 7 | Quest-starter item of a non-quest class | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T036, T041 audit (R4-behaviour OPEN) |
| 8 | Hover: tooltip, icon, count, cooldown | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T036: icons and counts visible, tooltips and cooldowns not reported |
| 9 | `?` legend: six categories, specialty row | PASS | 2026-12-18 screenshot (no words from the user; judged from the screenshot): the legend panel is open at the right of the window, title `Легенда`, six rows in display order with a colour swatch each (`Предметы заданий` yellow, `Экипировка` teal, `Расходуемые` pink, `Ремесло` tan, `Разное` slate blue-grey, `Хлам` dull red), then a seventh row with a dark swatch and `Специальный слот (не учитывается)`. Colours match the R8 hexes by eye only, not measured; the dark swatch is not claimed to be a 55% dim. Earlier: tooltip "Легенда" only |
| 10 | Empty one category, loot one | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T036 |
| 11 | Right-click potion/food in combat | PASS | 2026-12-18 user statements ("Both worked", "In combat, no errors"): the item was used, no Lua or "action blocked" error. Limits: item, tries and fight not described; no screenshot (see "Rows 11 and 13 results, 2026-12-18") |
| 12 | Loot during combat | PASS | 2026-12-18 user statements in chat (ruRU 1.60.1 build 71542, no screenshot): the item taken in combat appeared in the window within about 1-2 seconds ("in combat taken item appears in bag in 1-2 seconds"); asked whether the stack count was correct, whether it had the right category-colour bracket, and whether after combat ended it sat in its category's place with no gap, leftover or error, the user answered "All correct". Limits: no screenshot; the item and the fight were not described; the optional after-combat `/bagger debug` reading and the combat `/reload` pool gap were not run (see "Row 12 passed and T036 completed, 2026-12-18") |
| 13 | Open bags in combat | PASS | 2026-12-18 user statement ("Both worked"): the Bagger window opened in combat and the items were usable. Limits as row 11. The combat `/reload` pool gap (T026) was not run |
| 14 | Vendor: sell, buy; money matches default UI | PASS | 2026-12-18 batch, user statement "gold is changing" (a) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: 2026-12-17: money display renders (32g 21s 59c); vendor update not tested |
| 15 | Mail attach, trade, bank drag | PASS | 2026-12-18 batch, user statement "works" (b) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026 |
| 16 | Shift-click link; split stack | PASS | 2026-12-18 batch, user statement "works" (b) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026 |
| 17 | Swap a bag (out of combat) | PASS | 2026-12-18 batch, user statement "ok" (e) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026 |
| 18 | Move window, `/reload`, other character | PASS | 2026-12-18 batch, user statement "ok" (e) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026 |
| 19 | 0 money / large gold | PASS | 2026-12-18, user's words in chat, asked whether a character with no money shows `0c` in the footer and whether six figures of gold or more are shown in full, readable and clear of the free/total text: "Zero money shows 0c, large gold is readable". Zero money shows `0c`; a large amount of gold is shown readably. Limits: the exact amount of "large gold" (whether it reached six figures) and whether it stayed clear of the `free/total` text were not itemised beyond "readable"; no screenshot. Earlier: 2026-12-17: readable at width 320, no overlap with `26/76`, 32 gold only |
| 20 | Fresh login with an uncached item | PASS | 2026-12-18 batch, user statement "ok" (d) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T036 |
| 21 | All other addons disabled, repeat 1-4 (SC-005) | PASS | 2026-12-18 batch, user statement "ok" (h) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026; no run with other addons off |
| 22 | Game opens/closes bags at vendor, mail, bank, AH, trade | PASS | 2026-12-18 batch, user statement "works" (b) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026, T041 audit (R5-game-open OPEN) |
| 23 | Bag key, then vendor and leave: window stays open | PASS | 2026-12-18 user statement in chat, "Stayed open", asked whether the Bagger window stayed open after opening it with the bag key, opening a vendor and leaving (see "Row 23 passed and T026 completed, 2026-12-18"). Limits: vendor and other windows not itemised, no screenshot. Earlier: batch did not cover it; T026 |
| 24 | Specialty bag: dimmed empties, footer excludes them | PASS | 2026-12-18 batch, user statement "ok" (f) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T026, T060 re-run: only the keyring case seen (row 34) |
| 25 | Fresh character: no names, continuous grid, `G` button | PASS | 2026-12-18 batch, user statement "ok" (e) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: 2026-12-17 screenshot: no category names, no "Пусто" text, one continuous 9-column grid, a `Г` button left of `?`; the not-highlighted state is not provable from the screenshot. 2026-12-18 screenshot (OFF/default state): the title bar shows the `Г` button drawn in the same dark-red style as `?`, and no category names or "Пусто" text in the visible top part of the grid. The fresh-state check (`BaggerDB = nil` + `/reload`) and the full window were not shown |
| 26 | `G` button: groups on rows, highlight, tooltip | PASS | 2026-12-18 screenshot: separated layout (each group and the empty slots on their own rows with a small gap); the `Г` button appears active (red). User's words 2026-12-18: ON tooltip "Раздельные группы: вкл"; toggle-off: continuous grid returns, tooltip "Раздельные группы: выкл"; with the mouse away the button is lit "Only on hover" (the normal mouse-over highlight, no locked highlight left). Limit: the highlight staying while ON is judged from the screenshot appearance, not from a user statement |
| 27 | Separate groups kept after `/reload`, per character | PASS | 2026-12-18 batch, user statement "ok" (e) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: 2026-12-18 user statement 'Stayed on' (groups on, after `/reload`): the choice persisted on the tested character (`BaggerDB.chars[key].separateGroups`, FR-017). Other character (starts off, keeps its own choice) NOT TESTED |
| 28 | `G` button in combat | PASS | 2026-12-18 user statement "All ok" (see "Row 28 passed, 2026-12-18"; limits there: no screenshot; the fight, the number of clicks and the items used were not described) |
| 29 | Full inventory, button off and on: fits, refresh < 50 ms | PASS | 2026-12-18 user statement "Both fit, under 50ms" (see "Row 29 passed and T045 completed, 2026-12-18"; limits there: exact values not given, no screenshot). Earlier: T042: 3.69 ms on a full inventory (button off, one reading) and 6.17 ms after a loot burst |
| 30 | Hearthstone first slot, flat layout | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T060: an icon that looks like the Hearthstone is first; not confirmed, absence from Miscellaneous and bracket colour unchecked |
| 31 | Hearthstone, separate groups on | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: 2026-12-18 screenshot: with separate groups on, the Hearthstone sits alone on the first row and the first category group starts on the next row. Its bracket colour is not confirmed as Miscellaneous; moving it is row 32 (untested) |
| 32 | Move the Hearthstone, `/reload`: still first | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T060 |
| 33 | Keys after carried items, Miscellaneous bracket | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T060: five keys after all carried items in bag order, brackets visible; Miscellaneous colour not confirmed. 2026-12-18 (separated layout): keys at the end of the Miscellaneous group, after its other items; bracket colour still not confirmed |
| 34 | Empty keyring slots dimmed and last; footer excludes them; 0/N | PASS | T060: 3 empty keyring slots dimmed and last, footer 25/76; 2026-12-18: again dimmer and last, footer 26/76; slot-frame screenshot: dimming distinguishable. 2026-12-18 full-inventory screenshot (`19.png`): footer `0/76`, no ordinary empty slot left, the last three slots (end of the last row) are visibly darker, last, and not counted; user confirmed the inventory was full. Limit: the "dimmed" judgement is visual |
| 35 | Keyring key/button opens `BaggerFrame`, no default keyring window | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). The control is the open-all-bags key `B` (opens the default keyring window with the bags; Bagger hides it; user's words 2026-12-18, see "Keyring window result (R14-window), 2026-12-18"). Earlier: T060 (R14-window OPEN) |
| 36 | Right-click a key, in and out of combat | PASS | 2026-12-18 batch, user statement "ok" (g) (see "Checklist batch results, 2026-12-18"; limits there). Earlier: T060 (R14-setid OPEN) |
| 37 | `/bagger debug` prints keyring bag ID and slot count | PASS | 2026-12-18 12:29:27: `Bagger keyring bag: -1, slots: 8` (bag ID -1, `GetKeyRingSize()` 8, not 32) |

Counts (2026-12-18, after row 29 passed): PASS 37 (rows 1-37, all), PARTIAL 0, NOT TESTED 0 (37 rows in all). Before row 29: PASS 36 (rows 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 30, 31, 32, 33, 34, 35, 36, 37), PARTIAL 0, NOT TESTED 1 (row 29) (37 rows in all). Before row 28: PASS 35, NOT TESTED 2 (rows 28, 29). After row 19 passed: PASS 35 (rows 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 30, 31, 32, 33, 34, 35, 36, 37), PARTIAL 0, NOT TESTED 2 (rows 28, 29) (37 rows in all). Before row 19: PASS 34, PARTIAL 1. After row 12 passed: PASS 34 (rows 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 20, 21, 22, 23, 24, 25, 26, 27, 30, 31, 32, 33, 34, 35, 36, 37), PARTIAL 1 (row 19), NOT TESTED 2 (rows 28, 29) (37 rows in all). Before row 12: PASS 33, PARTIAL 2. Before row 23: PASS 32, NOT TESTED 3. Before row 4: PASS 31, PARTIAL 3. Before the batch: PASS 6, PARTIAL 12, NOT TESTED 19.

### Still to run in game to complete T045

The ordered list that stood here was cleared on 2026-12-18 by the batch statements (see "Checklist batch results, 2026-12-18"). Nothing remains for T045: rows 4, 12, 19, 23, 28 and 29 were removed 2026-12-18, all PASS. The R14 items are T041's follow-ups, not rows of §4.

1. **Row 29**: full inventory with the button off, then on: fits at the default scale, `/bagger debug` last refresh under 50 ms (only the button-off case, 3.69 ms, was read).
2. **R14 item** (audit, not a quickstart row; R14-window closed 2026-12-18): whether `BAG_UPDATE` fires with bag `-1` on a stand-alone key change and on growth (R14-event, PARTIAL since 2026-12-18: fires in a multi-bag burst; remaining step: add or remove a single key with nothing else moving and report whether `BAG_UPDATE -1` prints).

## Anywhere rows, first results, 2026-12-17

First "anywhere" checks, run by the user after updating the addon from main. Client 1.60.1, build
71427, ruRU. The user reported evidence only, with no pass/fail in words, so nothing here is a PASS
and no task changes state (T026, T036, T039, T041, T042, T045, T060 stay open).

**Evidence (verbatim)**
1. `/run print("cooldown API", type(C_Container.GetContainerItemCooldown), type(GetContainerItemCooldown))` at 20:57:48 -> `cooldown API function nil`. The table-returning `C_Container.GetContainerItemCooldown` exists; the legacy global is nil, so the `C_Container` path is the active one for `ns.Compat.GetCooldown`.
2. `/run print(type(MoneyFrame_SetType), type(MoneyFrame_Update), BaggerMoneyFrame ~= nil, BaggerMoneyFrame and BaggerMoneyFrame:IsShown())` at 20:58:18 -> `function function true true`. Both MoneyFrame functions exist; the Bagger money frame exists and is shown.
3. One screenshot of the Bagger window: footer `26/76`; a 9-column grid; the title bar shows the `Г` button, the `?` button and the close button; items grouped in category order with colour corner brackets; keys near the end; empty slots last with the default empty-slot art, the template's blue frame art visible on every slot including empty ones; no category names and no "Пусто" text; no default bag frame visible next to the window; the footer shows a money display (`32` gold, `21` silver, `59` copper, coin icons) at the right end, readable, not overlapping the `26/76` text.

**What this closes**
- T041 audit: R2-cooldown -> VERIFIED (1); R9-setType -> VERIFIED (2); R9-render -> PARTIAL (3 shows the display renders). Totals now 16 VERIFIED, 0 FAILED, 1 PARTIAL, 11 OPEN.
- T039 rows 14 and 19 -> PARTIAL; T045 rows 2, 14, 19, 25 -> PARTIAL (counts: PARTIAL 10, NOT TESTED 27, PASS 0).

**Interpretation limits**
- The screenshot does not prove the `Г` button is not highlighted, so row 25 stays PARTIAL.
- No default bag frame is visible, but the bag key, open-all key and bag-slot clicks were not reported: row 2 stays PARTIAL.
- 32 gold is not a "large gold" case; the update on `PLAYER_MONEY` after a vendor transaction and `0c` for zero money are untested (rows 14, 19 stay PARTIAL, R9-render keeps OPEN parts).
- Row 5 stays PARTIAL (grouping seen, items not counted). The legend was not opened (row 9 NOT TESTED). Rows 6, 7, 8, 10, 17, 18, 20, 26 and 27 are NOT TESTED; the cooldown API existing says nothing about a cooldown shown on a hovered item.

## Row 26 and 27 evidence, 2026-12-18

The user asked to record rows 26 and 27 and sent **one screenshot with no words**, so no pass/fail
statement exists for either row. Client 1.60.1, build 71427, ruRU, taken after updating the addon
from main. Nothing here is a PASS; no task changes state and no issue is closed (#54, #48 and #129
stay open).

**Evidence (screenshot of the Bagger window, separated layout)**
- The title bar shows the `Г` button, the `?` button and the close button. The `Г` button is drawn
  in an active (red) state; the user did not describe it, so it is recorded as "appears active (red)
  in the screenshot".
- The first row holds a single item (the Hearthstone icon, with a corner bracket) alone. The Quest
  items group (2 rows) starts on its own row below it with a small gap; then a group with one item
  (Equipment) alone on its row; then Consumables (2 rows); then Crafting (2 rows); then
  Miscellaneous, whose last items are the keys (red, purple, a hammer-like key, two silver keys) at
  the end of that group's single row.
- After a gap, the Empty area is three rows of empty slots with the default empty-slot art; the
  last three look dimmer (the keyring's three empty slots).
- Footer: `26/76` at the left; money `32` gold, `21` silver, `59` copper with coin icons at the right.
- No category names, no "Пусто" text, no default bag frame next to the window.

**What it shows**: the toggle can turn the separated layout on (each group, and the empty slots, on
their own rows with a small gap).

**What it does NOT show**
- The `Г` tooltip text ("Раздельные группы: вкл").
- A second click returning to the continuous grid, with the tooltip "выкл".
- Persistence after `/reload`, or per-character behaviour (row 27).
- That the button is highlighted because of the toggle: the red state is not described by the user.
- The Hearthstone's bracket colour or the keys' bracket colour as Miscellaneous (not confirmed from
  the picture); moving the Hearthstone (row 32); the 0/N footer case; vendor money updates or zero
  money.

**Status changes (T045 table, T060 and T039 sections updated to match)**

| Row | Before | After | Why |
|---|---|---|---|
| 26 | NOT TESTED | PARTIAL | Separated layout visible, button appears active; tooltip and toggle-off not reported |
| 27 | NOT TESTED | NOT TESTED | Nothing about `/reload` or another character reported |
| 31 | NOT TESTED | PARTIAL | Hearthstone alone on the first row, first group on the next row; bracket colour unconfirmed |
| 33 | PARTIAL | PARTIAL | Keys at the end of Miscellaneous after its other items; colour unconfirmed |
| 34 | PARTIAL | PARTIAL | Empty keyring slots last and dimmer, footer 26/76 excludes them; 0/N untested |
| 14, 19 | PARTIAL | PARTIAL | Money renders `32 | 21 | 59`; vendor update and zero money untested |

Counts after this: T045 PASS 0, PARTIAL 12 (rows 1, 2, 4, 5, 14, 19, 25, 26, 30, 31, 33, 34),
NOT TESTED 25.

**Update 2026-12-18 (row 27, user's words in chat)**: asked whether, with separate groups on, the choice
stayed on after `/reload`, the user answered "Stayed on". Row 27 -> **PARTIAL**: the choice persisted
across `/reload` on the tested character (persists via `BaggerDB.chars[key].separateGroups`, FR-017).
The other-character behaviour (starts off, keeps its own choice) was NOT reported and is NOT TESTED.
Counts now: T045 PASS 0, PARTIAL 13 (rows 1, 2, 4, 5, 14, 19, 25, 26, 27, 30, 31, 33, 34), NOT TESTED 24.
No task is ticked and no issue closed.

**Update 2026-12-18 (row 26 tooltip, user's words in chat)**: with separate groups on, the user hovered
the `Г` button and wrote: "Tooltip says \"Раздельные группы: вкл\"". That is exactly the expected ruRU
ON text. Together with the screenshot, the ON state is covered: separated layout, button active
(appearance only), tooltip text correct. Row 26 stays **PARTIAL**: the toggle-off half (click again →
continuous grid, highlight gone, tooltip "Раздельные группы: выкл") is NOT reported. Counts unchanged:
T045 PASS 0, PARTIAL 13, NOT TESTED 24. No task is ticked and no issue closed.

**Update 2026-12-18 (row 26 toggle-off, user's words in chat, ruRU)**: asked about clicking `Г` a second
time (separate groups OFF), the user answered: "1. the window returns to the continuous grid 2. the
highlight does not go away 3. the tooltip reads "Раздельные группы: выкл"". Items 1 and 3 match the
expected results (quickstart §4 row 26). Item 2 does NOT match: after turning off, the button should
not be highlighted (row 25: not highlighted in the default state). The code (`UI.UpdateGroupsButton`
in `UI/Frame.lua`: `LockHighlight()` when on, `UnlockHighlight()` when off; `UIPanelButtonTemplate`
button from `makeTitleButton`) is expected to release the locked highlight, so this is recorded as an
**UNRESOLVED DISCREPANCY**: reported: highlight stays after turning off; cause unconfirmed (mouse-over
vs a locked highlight that is not released); the user did not say whether the cursor was still on the
button (the template's normal mouse-over highlight is not locked and would light it while hovered),
whether it persists with the mouse away, or after `/reload`. Needs one more check: move the mouse away
from the button and compare it with the `?` button, then `/reload` with groups off and look again.
Row 26 stays **PARTIAL**. Counts unchanged: T045 PASS 0, PARTIAL 13, NOT TESTED 24. No task is ticked,
no issue closed, no code changed.

**Update 2026-12-18 (row 26 highlight discrepancy RESOLVED: not a bug, user's words in chat)**: asked
whether `Г` stays lit with the mouse away after turning groups off, the user answered: "Only on hover".
So after turning the setting off the button is lit only while the cursor is over it, which is the
normal mouse-over highlight of the template button; no locked highlight is left. The earlier
discrepancy ("the highlight does not go away") is **RESOLVED: not a bug**, and no code change is needed.
All expected results of row 26 are now reported: separated layout with a small gap per group and the
empty slots on their own rows (screenshot); button active while on (screenshot appearance; "Only on
hover" for the OFF state implies the locked highlight is released); ON tooltip "Раздельные группы: вкл"
and OFF tooltip "Раздельные группы: выкл" (user words); click back to the continuous grid (user
words). Row 26 -> **PASS**. Honest limit: the "highlight stays while ON" part is judged from the
screenshot's appearance (button drawn red/active), not from a user statement. Row 27 stays PARTIAL
(other character NOT TESTED) and row 25 stays PARTIAL (fresh state / `BaggerDB = nil` and the
not-highlighted default state unreported). Counts now: T045 PASS 1 (row 26), PARTIAL 12 (rows 1, 2, 4,
5, 14, 19, 25, 27, 30, 31, 33, 34), NOT TESTED 24. No task is ticked and no issue closed (#54 stays
open).

**Still to report for rows 26 and 27**
1. Row 26: nothing; PASS (see the update above).
2. Row 27: the `/reload` part is reported ('Stayed on'). Still to report: log on a second character and
   confirm the toggle starts off, switch it on, `/reload`, log back to the first character and confirm
   each keeps its own choice.

## Tooltip screenshots, 2026-12-18

The user sent **two screenshots with no words** (client 1.60.1, build 71427, ruRU). Only what is
visible is recorded; no task is ticked and no issue is closed (#54, #48, #129, #51, #50, #45 stay open).

**Screenshot 1** (top of the Bagger window): a continuous grid (separate groups OFF) and a tooltip
"Раздельные группы: выкл" next to the title-bar buttons, the cursor over `Г`. The `Г`, `?` and close
buttons are visible, `Г` in the same dark-red style as `?`. No category names or "Пусто" text in the
visible part of the window. This matches the OFF tooltip the user reported earlier (row 26 stays PASS).

**Screenshot 2** (top of the Bagger window): a tooltip "Легенда" next to the title-bar buttons, the
cursor over `?`. The tooltip text is correct (`ns.L.LEGEND` in ruRU). The legend PANEL is **not**
visible in the screenshot (not clicked, or out of frame: unknown).

**What it does NOT show**: the legend panel content (six categories with colours, the dimmed
specialty-slot row); the fresh state (`BaggerDB = nil` + `/reload`); the lower part of the window.

**Status changes**: row 9 NOT TESTED -> PARTIAL (tooltip only); row 25 stays PARTIAL (extra note);
row 26 stays PASS. Counts now: T045 PASS 1 (row 26), PARTIAL 13 (rows 1, 2, 4, 5, 9, 14, 19, 25, 27,
30, 31, 33, 34), NOT TESTED 23. Row 9 still needs: click `?`, report or screenshot the legend panel
(six categories with their colours, then the dimmed specialty-slot row).

## Legend panel screenshot, 2026-12-18

The user sent **one screenshot with no words** (client 1.60.1, build 71427, ruRU), judged from the
image only. The Bagger window (footer `26/76`, money `32 | 21 | 59`, title bar with `Г`, `?` and close)
has the legend panel open at its right: title `Легенда`, then six rows, each a colour swatch and the
category name, in this order: `Предметы заданий` (yellow), `Экипировка` (teal), `Расходуемые` (pink),
`Ремесло` (tan), `Разное` (slate blue-grey), `Хлам` (dull red); then a seventh row with a dark swatch
and `Специальный слот (не учитывается)`. The colours match research R8 by eye only (not measured). The
specialty swatch is only recorded as a dark swatch, not as a 55% dim slot.

**Status change**: row 9 PARTIAL -> **PASS**. Counts now: T045 PASS 2 (rows 9, 26), PARTIAL 12
(rows 1, 2, 4, 5, 14, 19, 25, 27, 30, 31, 33, 34), NOT TESTED 23. No task is ticked and no issue
is closed (#54, #48, #129, #51, #50, #45 stay open).

### Slot art inconsistency (template frame art), 2026-12-18

Observation from the same screenshot (not a row result). The template's bright blue frame art appears
on SOME buttons and not on others, in an irregular pattern:

- Item slots: most have the blue frame; a few have none, for example the first slot of the second row
  (a dark bomb-like icon with no blue frame). The corner brackets show on item slots.
- Empty slots of the Empty area: some have the blue frame, others show only the dark default
  empty-slot art. Seen: in the first empty row (below the keyring-looking items row) the first five
  empty slots are dark and the last three are framed; in the next rows frames and dark slots alternate
  irregularly (for example a dark slot at the third position of the following row, two dark slots at
  the start of the row after). The last row has four framed empty slots; the last three slots are at
  the bottom row, whether they carry the 55% dim cannot be told.

**Consequence for verification**: a missing blue frame on an empty slot can look like the 55%
specialty dimming, so row 24 (specialty slot dimming) and row 34 (keyring empties dimmed) cannot be
judged reliably from screenshots until the slot art is consistent. Rows 24 and 34 keep their status.

## /bagger debug output, 2026-12-18

Pasted by the user on 2026-12-18 12:29:27 (client time) from `/bagger debug`. The user did not say
whether the Bagger window was open or the inventory full; the footer in the latest screenshots read
26 free of 76, so the inventory was **not** full.

```
Bagger client 1.60.1 (build 71542, Dec 16 2026), interface 16001
Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true
Bagger keyring bag: -1, slots: 8
Bagger hooks missing on this build: ToggleKeyRing
Bagger empty slot art: bags-item-slot64
Bagger slot frame: normal texture none, Bagger frame shown false
Bagger last full refresh: 14.69 ms
```

Interpretations, each limited to what its line proves:

- **(a) Client build changed.** The client now reports build 71542 (Dec 16 2026), interface 16001.
  R1, T015a, constitution 1.0.2 Principle I and CLAUDE.md "Client facts" say build 71427 (Dec 10
  2026). The interface number is unchanged and the Compat booleans agree with T015a, so no code
  impact is known, but the recorded build is stale. R1 now carries a note. **Follow-up for the user**
  (not done here): a PATCH amendment of the constitution's Principle I through
  `/speckit-constitution`, and a CLAUDE.md "Client facts" line, to name build 71542. Neither file
  was edited.
- **(b) Compat booleans** are identical to T015a (C_Container yes, instant info no, quest info yes,
  bag family yes): audit rows R2, R3, R4, R13-api stay VERIFIED.
- **(c) `keyring bag: -1, slots: 8`** matches the expected T059/T060 row 37 output (bag ID -1,
  `GetKeyRingSize()` = 8, not 32): row 37 is **PASS** (T045 and T060 tables); audit row R14-size
  VERIFIED.
- **(d) `hooks missing: ToggleKeyRing`** is the expected result: the function does not exist on this
  client (R14). Audit row R14-togglekeyring VERIFIED. It says nothing about how the game opens the
  keyring window (R14-window stays OPEN).
- **(e) `empty slot art: bags-item-slot64`**: the first candidate of the empty-slot art list was
  selected, so the atlas works on this client. Audit row R8-emptyart VERIFIED (selection only, not
  how it looks).
- **(f) `last full refresh: 14.69 ms`** is a measured value: under the 50 ms limit, but not taken
  with a full inventory (26 of 76 free, about 50 occupied). Row 4 and the T042 measurement stay
  **PARTIAL**; row 29 stays NOT TESTED. Still open: full inventory, burst loot, in combat.
- **(g) `slot frame: normal texture none, Bagger frame shown false`** is **OPEN**. "normal texture
  none" is the expected result (the template's normal texture is cleared). "Bagger frame shown
  false" for `BaggerItemButton1` is not a pass and not (yet) a confirmed rendering bug. Hypotheses:
  that pool button was never updated (so no frame yet); the frame is not shown in `Update`; or the
  diagnostic reads the wrong field.

**Code reading (not an in-game result)** of `UI/ItemButtons.lua` and `Core.lua` at main (PR #159):

- `frameOf(button)` creates the four edge textures lazily and is called only from
  `ItemButtons.Update` (`frameOf(button)` next to `backgroundOf`). `createButton` does not call it.
- `Init` creates the whole pool at login: `(NUM_BAG_SLOTS+1) * 36 + keyring` = 224 buttons, named
  `BaggerItemButton1..224`, all in the `free` list in creation order. `Acquire` takes
  `table.remove(free)`, the **last** element, so buttons are used from number 224 downwards. With 76
  slots, `BaggerItemButton1` is never acquired, never reaches `Update`, and has no `baggerFrame`.
- `DiagnosticLine` prints `tostring(f and f:IsShown() or false)`; with `baggerFrame == nil` it prints
  `false`. When the frame exists, `baggerFrame:IsShown()` is the first edge texture's `IsShown()`
  (explicit Show, so true for an updated button), so the field read is not wrong.
- Conclusion: the code supports the hypothesis "the diagnostic looked at an unbound pool button".
  The line was uninformative about the frame on real slots; this is a diagnostic bug, not evidence
  of a rendering bug. Whether bound slots really show the frame is **still unverified**.
- Fix (separate commit, same PR): `/bagger debug` now samples a **bound** button
  (`ItemButtons.SampleButton()`), prints its name, and says `no bound button yet` when none exists.
  Unit test added; `luacheck .` 0 warnings; `busted` 241 successes.

**What the user must give next**: (1) was the Bagger window open when `/bagger debug` was run, and
(2) after updating, run `/bagger debug` with the window open: the line must end with
`Bagger frame shown true (BaggerItemButtonN)`; (3) a screenshot showing whether slots visibly have
the thin grey-blue frame. Rows 24 and 34 are still affected by the slot art question.

**Counts after this section**: T045 PASS 3 (rows 9, 26, 37), PARTIAL 12, NOT TESTED 22; T041 audit
19 VERIFIED, 0 FAILED, 1 PARTIAL, 12 OPEN (32 rows). No task ticked, no issue closed (#54, #48,
#129, #51, #50, #45 stay open).

### Slot frame screenshot, 2026-12-18

The user sent **one screenshot with no words**, after the `/bagger debug` output. Recorded only
what it shows: the Bagger window, continuous grid (separate groups off), footer `26/76`, money
`32 | 21 | 59`. Every slot, occupied and empty, shows the same thin grey-blue frame; no bright blue
template frame on any slot; the empty slots use the default empty-slot art consistently; the corner
brackets are visible on item slots. In the Empty area the last three slots (bottom row, after one
ordinary empty slot) are visibly darker than the other empty slots, consistent with the keyring's
3 empty slots being dimmed (29 empty slots = 26 general-purpose + 3 keyring, matching the footer's
26 free). The user did not say in words whether the window was open at the earlier `/bagger debug`
run.

- **RESOLVED in game (screenshot 2026-12-18)**: the "Slot art inconsistency" above is gone:
  consistent thin frame on every slot, template blue frame gone (PR #159 works visibly).
- **`Bagger frame shown false`**: since the frames are visibly shown, the earlier line was
  uninformative, as the code reading found (unbound pool button `BaggerItemButton1`). The diagnostic
  was already fixed in PR #160 (`ItemButtons.SampleButton()`); no further code change. Audit row
  R6-slotframe is PARTIAL until the corrected line is run with the window open.
- **Rows**: row 34 stays PARTIAL ("dimming now distinguishable (screenshot)"; the 0/N case is not
  covered). Row 24 stays NOT TESTED (no specialty bag in the evidence; the keyring is not a bag
  family). Rows 5, 30, 33 unchanged. T045 counts unchanged: PASS 3, PARTIAL 12, NOT TESTED 22; T041
  audit 19 VERIFIED, 0 FAILED, 2 PARTIAL, 11 OPEN. No task ticked, no issue closed.

## /bagger debug output, 2026-12-18 12:46:41 (updated addon)

Pasted by the user on 2026-12-18 at 12:46:41 (client time) from `/bagger debug`, after updating the
installed addon to current main (commit 2fe2b4e). The earlier runs at 12:29, 12:36 and 12:43 still
printed the old line format because the installed copy was older than commit 5027c96.

```
Bagger client 1.60.1 (build 71542, Dec 16 2026), interface 16001
Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true
Bagger keyring bag: -1, slots: 8
Bagger hooks missing on this build: ToggleKeyRing
Bagger empty slot art: bags-item-slot64
Bagger slot frame: normal texture none, Bagger frame shown true (BaggerItemButton224)
Bagger last full refresh: 7.45 ms
```

**Process note**: merging PRs on GitHub does not update the local main checkout in `/mnt/hgfs/Bagger`
(the copy the game loads); run `git pull --ff-only` there before testing in game. This is why three
runs showed the old format.

Interpretations, each limited to what the lines prove:

- **(a) Slot frame: VERIFIED.** `normal texture none` (the template's normal texture is cleared) and
  `Bagger frame shown true` on `BaggerItemButton224`, a button bound to a slot. With the 2026-12-18
  screenshot (consistent frame on every slot) audit row R6-slotframe becomes VERIFIED. The fix of
  commit 5027c96 works as intended: the line now reads a bound button.
- **(b) `BaggerItemButton224`** is consistent with the pool size (6 bag slots * 36 + 8 keyring slots
  = 224 buttons). Code reading: `Acquire` pops the last pooled button, so 224 is the first one
  bound, and `ItemButtons.SampleButton()` returns a bound button. Consistent with, not proof of, that
  pool layout.
- **(c) `last full refresh: 7.45 ms`** is a second measured value for T042 and rows 4/29: under the
  50 ms limit, but not a full-inventory measurement (the footer in the latest screenshot read 26 free
  of 76; the inventory state at this time was not stated) and taken after a `/reload` (the first
  refresh after a reload also creates the pooled buttons). T042 and row 4 stay PARTIAL, row 29 NOT
  TESTED. Remaining: a full-inventory reading, a burst-loot reading, an in-combat reading.
- **(d)** Everything else is identical to the 12:29 output (keyring -1/8, `ToggleKeyRing` missing,
  empty-slot art atlas, Compat booleans): no new information.

**Counts after this section**: T045 PASS 3 (rows 9, 26, 37), PARTIAL 12, NOT TESTED 22 (37 rows);
T041 audit 20 VERIFIED, 0 FAILED, 1 PARTIAL (R9-render), 11 OPEN (32 rows). No task ticked, no issue
closed (#54, #48, #129, #51, #50, #45 stay open).

## Full inventory results, 2026-12-18

Client 1.60.1, build 71542, ruRU, addon at main 2fe2b4e or later. Three pieces of evidence: a
screenshot (`19.png`, no words), the `/bagger debug` output pasted at 13:05:11 (client time), and the
user's one-line confirmation in words.

**Screenshot** (Bagger window, continuous grid, separate groups off). Described from what is visible:
footer `0/76`; money `32 | 21 | 59`; 8 columns. Rows 1 to 10 are completely filled (10 x 8 = 80
slots with an item, large stacks of the same consumable fill several rows; visible stack counts
include 3, 15, 20, 19, 18, 2, 17, 7, 10, 11 and 5); the 11th (last) row holds 1 item (a key) followed
by 3 darker slots. Total counted: **84 slots** (81 with an item + 3 dark). The thin grey-blue Bagger
frame is on every slot, the corner brackets are visible, the window fits on screen with no overlap
with the footer, and there is no ordinary empty slot: the Empty area is only the three dark slots
at the end.

**Slot total versus 76.** The brief expected 76 slots in the screenshot. 84 were counted. The
difference is 8 = the keyring size reported by the same debug output (`keyring bag: -1, slots: 8`):
the footer's 76 counts general-purpose slots only, so 76 + 8 = 84. That works out if 5 of the 81
occupied slots are keys (the T060 check recorded five keys; five key-like icons are visible at the
end, in the last two rows, before the three dark slots), 3 are empty keyring slots, and 76 are
general-purpose slots. I could not identify each item from the image, so this is a reconciliation,
not a proof. Because the visible total is not 76, row 4 is recorded PARTIAL (see below).

**`/bagger debug`, 13:05:11:**

```
Bagger client 1.60.1 (build 71542, Dec 16 2026), interface 16001
Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true
Bagger keyring bag: -1, slots: 8
Bagger hooks missing on this build: ToggleKeyRing
Bagger empty slot art: bags-item-slot64
Bagger slot frame: normal texture none, Bagger frame shown true (BaggerItemButton224)
Bagger last full refresh: 3.69 ms
```

Identical to the 12:46:41 output except the refresh time. **User, in answer to "was this reading
taken at the full inventory, 0/76?": "Yes, it was full".**

**Recorded**

- **Row 34 -> PASS.** All parts seen: the three empty keyring slots are darker and last, the footer
  excludes them, and it reads `0/76` with every general-purpose slot full. Limit: "dimmed" is a
  visual judgement (the three slots look darker).
- **Row 4 -> stays PARTIAL.** Met: last refresh `3.69 ms` on the full inventory (< 50 ms, user
  confirmed full; a single reading, taken after several refreshes; the user did not take three), free = 0/76 (footer), the window fits on screen (screenshot). Not met:
  the slot total is 84, not 76 (explained by the keyring above, not verified item by item), and no
  individual item was checked against the bag contents, so "every item shown once" is not proven.
  Closing step: count the keyring items (5 keys + 3 empty) or compare the bag contents once.
- **T042: the "under 50 ms on a full inventory" criterion is MET by one reading (3.69 ms).** The
  12:29 (14.69 ms), 12:46 (7.45 ms, right after `/reload`) and 12:52 (3.04 ms, inventory state not
  stated) readings are context only. Still open: burst-loot reading and in-combat reading. T042
  stays unticked, issue #51 open.
- **Row 29** unchanged (NOT TESTED): the button off/on comparison on a full inventory was not run
  (the screenshot is in the continuous layout only). **Row 24** stays NOT TESTED: no specialty bag
  in the evidence (the keyring is not a bag family).
- **T041 audit**: R7-timing OPEN -> PARTIAL (the full-inventory part VERIFIED).

**Counts after this section**: T045 PASS 4 (rows 9, 26, 34, 37), PARTIAL 11 (rows 1, 2, 4, 5, 14, 19,
25, 27, 30, 31, 33), NOT TESTED 22 (37 rows); T041 audit 20 VERIFIED, 0 FAILED, 2 PARTIAL (R9-render,
R7-timing), 10 OPEN (32 rows). No task ticked, no issue closed (#54, #48, #129, #51, #50, #45 stay
open).

## Burst-loot result, 2026-12-18 (summary)

- **T042: the burst-loot criterion is MET by one reading (6.17 ms, 13:23:21, right after looting
  several items quickly).** Item count and burst duration not stated; the value is the last full
  refresh (the flush after the burst's `BAG_UPDATE_DELAYED`); `BAG_UPDATE` events were not counted.
  Still open: the in-combat reading (during combat the layout is deferred and `last full refresh` may
  keep its old value; run `/bagger debug` again after combat ends). T042 stays unticked, issue #51
  open.
- **T041 audit R7-timing stays PARTIAL** (full-inventory and burst-loot parts VERIFIED; the combat
  reading is missing).
- **T045**: no row changes state; counts unchanged: PASS 4 (rows 9, 26, 34, 37), PARTIAL 11, NOT
  TESTED 22 (37 rows); T041 audit 20 VERIFIED, 0 FAILED, 2 PARTIAL, 10 OPEN. No task ticked, no issue
  closed (#54, #48, #129, #51, #50, #45 stay open).

## In-combat result and T042 completion, 2026-12-18 (summary)

- **T042 COMPLETE.** In-combat reading (13:25:33, window open): `last full refresh` stayed 6.17 ms, no
  Lua or "action blocked" error ("In combat, no errors"): deferred layout, as designed. Limits: what the
  user did in combat is unknown, the after-combat reading was not provided, fight length unknown.
  Rows 11, 12, 13 stay NOT TESTED. `T042` ticked in `tasks.md`; issue #51 closes with its PR.
- **T041 audit: R7-timing PARTIAL -> VERIFIED.** Totals now 21 VERIFIED, 0 FAILED, 1 PARTIAL (R9-render),
  10 OPEN (32 rows).
- **T045**: no row changes state (row 4 stays PARTIAL as recorded); counts unchanged: PASS 4 (rows 9,
  26, 34, 37), PARTIAL 11, NOT TESTED 22 (37 rows). T045 stays open (issue #54), as do #48, #129, #50.

## Rows 11 and 13 results, 2026-12-18 (summary)

Evidence: the user's own words in chat, 2026-12-18, ruRU client 1.60.1 build 71542, addon on current
main. No screenshot. After the `/bagger debug` reading taken in combat with the window open ("In
combat, no errors": no Lua or "action blocked" error), the user was asked: "Row 13: did the Bagger
window open and were the items usable? Row 11: did right-clicking a potion or food use it, any
'action blocked' or Lua error?" and answered: "Both worked".

- **Row 13 (open bags in combat): PASS.** The window opened and the items were usable.
- **Row 11 (use an item in combat): PASS.** Right-clicking a potion/food used it, no error (the user
  reported no errors in combat).
- **Limits:** the exact item used, the number of tries and the fight were not described. The evidence is
  the user's statements.
- **T041 audit:** R6-combat OPEN -> VERIFIED, only for the combat use of an item and opening the window
  in combat: the template-driven secure click path with `ContainerFrameItemButtonTemplate` buttons whose
  `IsProtected()` is false works in the game. The holder-ID parent convention for normal bags is thereby
  verified for use-by-right-click in combat. R6-click stays OPEN (drag, split, link: rows 15/16; keyring
  bag `-1` `SetID`: row 36). Totals: 22 VERIFIED, 0 FAILED, 1 PARTIAL (R9-render), 9 OPEN (32 rows).
- **T045:** rows 11 and 13 PASS. Counts: PASS 6 (rows 9, 11, 13, 26, 34, 37), PARTIAL 11, NOT TESTED 20
  (37 rows).
- **Still NOT TESTED:** row 12 (loot in combat: in-place update, re-layout after combat), the
  after-combat `/bagger debug` reading (optional), and the combat `/reload` pool gap (T026).
- T026 stays open (its other rows are pending). No task ticked, no issue closed (#54, #48, #129, #50,
  #45 stay open).

## Row 12 partial result, 2026-12-18 (summary)

Evidence: the user's own words in chat, 2026-12-18, ruRU client 1.60.1 build 71542, addon on current
main, no screenshot. Two numbered statements after the rows 11/13 results: "1. in combat taken item
appears in bag in 1-2 seconds" and "2. potion can be taken while in combat".

- **Row 12 (loot during combat): NOT TESTED -> PARTIAL.** An item taken in combat appears in the
  window within about 1-2 seconds (user). This is consistent with the designed cosmetic update on
  `BAG_UPDATE_DELAYED` with the layout deferred (FR-014a), and covers only the "icon appears" part.
  **Not reported:** whether the stack count and the category bracket colour were right, whether the
  item sits in the correct place after combat ends (the re-flow half of the row), and whether any error
  appeared for this test (the earlier "In combat, no errors" was for a different combat).
- **Supplementary statement for row 11:** "potion can be taken while in combat": a potion could be
  taken (used or picked up: unspecified) in combat. It is not used to widen row 11 beyond "Both worked".
  Picking up or dragging an item in combat is **unspecified** (drag/pick-up belongs to rows 15/16 and
  the R6-click audit row, which stay as recorded).
- **T041 audit:** R6-combat stays VERIFIED as recorded; no row changes (no audit row covers the
  cosmetic update in combat, none was invented). Totals unchanged: 22 VERIFIED, 0 FAILED, 1 PARTIAL
  (R9-render), 9 OPEN (32 rows).
- **T045:** row 12 NOT TESTED -> PARTIAL. Counts: PASS 6 (rows 9, 11, 13, 26, 34, 37), PARTIAL 12 (rows
  1, 2, 4, 5, 12, 14, 19, 25, 27, 30, 31, 33), NOT TESTED 19 (37 rows). T026 row 12 mirrored.
- **Row 12 still needs only:** check the stack count and bracket colour of the looted item, and that
  after combat ends it sits in its category's place with no error.
- No task ticked, no issue closed (#54, #48, #129, #50, #45 stay open).

## Checklist batch results, 2026-12-18

Evidence: the user's own words in chat, 2026-12-18, ruRU client 1.60.1 build 71542, addon on current
main. Short statements, **no screenshots and no numbers**, given after a list of what to check; the
user answered each item. The evidence standard is the one used for rows 11 and 13: PASS on the user's
statement, with the limits spelled out. Nothing was upgraded beyond what a statement says.

| | Question asked | Answer (verbatim) | Rows |
|---|---|---|---|
| (a) | Vendor (row 14): Sell and buy, and check the money display. | "gold is changing" | 14 |
| (b) | Mail, bank, auction house and trade (rows 15, 16, 22 and 23): Attach and drag an item, shift-click and split, then check the window opens and closes with each window. | "works" | 15, 16, 22 (23 not covered) |
| (c) | Bag keys (rows 2 and 3): Press the bag key, the open-all key and click each bag slot. | "ok" | 2, 3 |
| (d) | Categories (rows 5 to 8, 10 and 20): The category mix and the individual item checks. | "ok" | 5, 6, 7, 8, 10, 20 |
| (e) | Window settings (rows 17, 18, 25 and 27): Swap a bag, move the window and /reload. The BaggerDB = nil check and the second character. | "ok" | 17, 18, 25, 27 |
| (f) | Specialty bag (row 24): A real specialty bag. | "ok" | 24 |
| (g) | Keyring and Hearthstone (rows 30 to 33, 35 and 36): The keyring window is hidden, a key can be used, and the Hearthstone stays first. | "ok" | 30, 31, 32, 33, 35, 36 |
| (h) | Other addons off (row 21). | "ok" | 21 (and row 1) |

### Row decisions (current quickstart §4 wording)

- **Row 14: PASS** for "money updates after selling and buying". Limit: "matches the default UI" was not stated; the statement is "gold is changing".
- **Rows 15, 16, 22: PASS** ("works"). Limits: which of mail, trade, bank and auction house were tried, and which window opened and closed the Bagger window, were not itemised.
- **Row 23: unchanged (NOT TESTED).** "Window opens and closes with each window" does not state the "opened with the bag key, stays open after leaving a vendor" scenario: **not explicitly covered**.
- **Rows 2, 3: PASS** ("ok"). No per-key detail, no screenshot.
- **Rows 5, 6, 7, 8, 10, 20: PASS** on "ok". Limits: the 95% classification count of row 5, the exact items, and which uncached item was used for row 20 were not given; no misplaced item was reported.
- **Row 9** was already PASS (legend panel screenshot).
- **Rows 17, 18, 25, 27: PASS** on "ok". The statement included the `BaggerDB = nil` fresh-state check (row 25) and the second character (row 27, with the earlier "Stayed on" after `/reload`). Limits: no screenshot of the fresh state.
- **Row 24: PASS** on "ok" for a real specialty bag. Limits: which bag, the 0/N value, and the "item put in a dimmed slot looks normal" detail were not itemised.
- **Rows 30, 31, 32, 33, 35, 36: PASS** on "ok". Limits: how the game opens the default keyring window was **not named**; whether a key was used at a lock or only right-clicked, in and out of combat, was not itemised; whether the Hearthstone bracket colour is Miscellaneous was not stated.
- **Rows 34 and 37** were already PASS.
- **Row 21: PASS** on "ok" (SC-005, standalone). Because row 21 repeats rows 1-4, **row 1 is PASS only through that statement**. Rows 2 and 3 also have their own statement (c). **Row 4 is unchanged (PARTIAL)**: the 84-vs-76 slot reconciliation recorded after PR #163 is not accepted by the user and the item-by-item comparison was not done.
- **Row 12 stays PARTIAL**; **row 19 stays PARTIAL** (the 0-copper and six-figure-gold cases were not reported); **rows 28 and 29 stay NOT TESTED** (no statement covers `G` in combat or the full-inventory on/off run).

### Counts

- **T045 table (37 rows): PASS 31** (rows 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 20, 21, 22, 24, 25, 26, 27, 30, 31, 32, 33, 34, 35, 36, 37), **PARTIAL 3** (rows 4, 12, 19), **NOT TESTED 3** (rows 23, 28, 29). Before: PASS 6, PARTIAL 12, NOT TESTED 19.
- **T041 audit (32 rows): 28 VERIFIED, 0 FAILED, 2 PARTIAL (R5-game-open, R9-render), 2 OPEN (R14-window, R14-event).** Before: 22 / 0 / 1 / 9. R14-setid VERIFIED as "user: ok" for rows 35 and 36 (limits above). R14-window stays OPEN because the opening function was not named; R14-event stays OPEN (no `BAG_UPDATE` listener result).

### Task status

- **T060: COMPLETE.** Criteria: rows 30-37 and re-runs 5, 9, 24, 25, 26 are PASS; results recorded; CHANGELOG entries exist. R14-window and R14-event are follow-ups, not failures.
- **T026: not complete.** Blocked by row 4 (PARTIAL) and row 23 (NOT TESTED).
- **T036: not complete.** Blocked by row 12 (PARTIAL).
- **T039: not complete.** Blocked by row 19 (PARTIAL).
- **T041: not complete.** Blocked by R14-window, R14-event (OPEN), R5-game-open and R9-render (PARTIAL).
- **T045: not complete.** Blocked by rows 4, 12, 19, 23, 28, 29, plus the R14 items above.

## Row 4 accepted as PASS, 2026-12-18

Docs only; no code changed. The user's words in chat on 2026-12-18, answering "Row 4: Do you accept
the keyring explanation for the 84 slots (76 ordinary plus the keyring's 8)? Say yes and it becomes
a pass.": **"Yes, accept it"**.

- **Row 4: PASS.** Evidence: footer `0/76` on a full inventory (free = 0/N), the window fits on
  screen, last full refresh 3.69 ms (< 50 ms; one reading, user-confirmed full inventory), and the
  user's acceptance that the 84 visible slots are 76 ordinary + 8 keyring slots.
- **Limit:** the "every item shown once" criterion rests on the slot reconciliation and the user's
  acceptance, not on an item-by-item comparison with the bag contents. That comparison was not done.
- **T045 counts (37 rows): PASS 32** (rows 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 20,
  21, 22, 24, 25, 26, 27, 30, 31, 32, 33, 34, 35, 36, 37), **PARTIAL 2** (rows 12, 19), **NOT TESTED 3**
  (rows 23, 28, 29). Before: PASS 31, PARTIAL 3.
- **T026: not complete.** Its list (rows 1-4, 11, 13, 15-18, 21-24) is now all PASS except **row 23**
  (NOT TESTED: "open the window with the bag key, then open a vendor and leave: it stays open"; the
  user's earlier statement "works" does not cover it). Row 23 alone blocks T026: it stays unticked and
  issue #35 stays open.
- **T045: not complete.** Blocked by rows 12, 19, 23, 28, 29, plus the R14 items.
- No task ticked and no issue closed (#54, #48, #50, #45, #35 stay open).

## Row 23 passed and T026 completed, 2026-12-18

Docs only; no code changed. The user's words in chat on 2026-12-18, answering "Row 23: close the
Bagger window, open it with the bag key, then open a vendor window and leave the vendor: did the
Bagger window stay open? It should, because you opened it yourself": **"Stayed open"**.

- **Row 23: PASS.** Covers the `openedByGame=false` path: a window the player opened stays open when
  the game's `Close*` calls arrive on leaving the vendor (FR-002a). With row 22 ("works": the game's
  own opening and closing at vendor, mail, bank, AH, trade) both halves of FR-002a are verified.
- **Limits:** the user did not itemise which vendor or whether other windows were tried; no screenshot.
- **T041 audit: R5-game-open PARTIAL -> VERIFIED.** Totals: 29 VERIFIED, 0 FAILED, 1 PARTIAL
  (R9-render), 2 OPEN (R14-window, R14-event); 32 rows. T041 stays unticked.
- **T045 counts (37 rows): PASS 33** (rows 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 20,
  21, 22, 23, 24, 25, 26, 27, 30, 31, 32, 33, 34, 35, 36, 37), **PARTIAL 2** (rows 12, 19),
  **NOT TESTED 2** (rows 28, 29). Before: PASS 32, NOT TESTED 3.
- **T026: COMPLETE.** Rows 1-4, 11, 13, 15-18, 21-24 are all PASS in the T045 table. The line's other
  requirement, `/bagger debug` agreeing with T015a, is met by the 2026-12-18 outputs recorded above:
  build 71542 (earlier 71427, a recorded difference), interface unchanged 16001, Compat booleans
  identical (`HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true`).
  Ticked in `tasks.md`; issue #35 closes with the PR.
- **Still blocked:** T036 by row 12; T039 by row 19; T041 by R14-window, R14-event and R9-render;
  T045 by rows 12, 19, 28, 29 and the R14 items. Issues #54, #48, #50, #45 stay open.

## Row 12 passed and T036 completed, 2026-12-18

Docs only; no code changed. The user's words in chat on 2026-12-18, answering "Row 12: was the stack
count on the looted item correct? did it have the right category-colour bracket? after combat ended
did it sit in its category's place with no gap or leftover and no error?": **"All correct"**.

- **Row 12: PARTIAL -> PASS.** With the earlier statement (the item taken in combat appears in the
  window within about 1-2 seconds), the stack count and the category bracket colour were correct and,
  after combat ended, the item sat in its category's place with no error (FR-014a).
- **Limits:** no screenshot; the item and the fight were not described. The optional after-combat
  `/bagger debug` reading and the combat `/reload` pool gap (T026) were not run.
- **T045 counts (37 rows): PASS 34** (rows 1-18, 20-27, 30-37), **PARTIAL 1** (row 19), **NOT TESTED 2**
  (rows 28, 29). Before: PASS 33, PARTIAL 2.
- **T036: COMPLETE.** Rows 5, 6, 7, 8, 9, 10, 12 and 20 are all PASS in the T045 table. The
  `luacheck .` and `busted` part is met by the clean runs at this commit (see the PR). Ticked in
  `tasks.md`; issue #45 closes with the PR.
- **Still blocked:** T039 by row 19; T041 by R14-window, R14-event and R9-render; T045 by rows 19, 28,
  29 and the R14 items. Issues #54, #48, #50 stay open.

## BAG_UPDATE keyring listener, 2026-12-18

Docs only; no code changed. Client 1.60.1, build 71542, ruRU, addon on current `main`.

**Process note:** the first, long `/run` lines printed nothing; most likely the first exceeded the chat
box's 255-character limit. The listener was rebuilt in short steps. Keep `/run` lines in the quickstart
under 255 characters and prefer several short lines (quickstart §3 now has the short version).

**Setup (user, in order):** `/run BL = CreateFrame("Frame")`; `/run BL:RegisterEvent("BAG_UPDATE");
BL:RegisterEvent("BAG_UPDATE_DELAYED")`; `/run BL:SetScript("OnEvent", function(s, e, ...) print(e, ...) end)`;
then `/run print(BL, BL:IsEventRegistered("BAG_UPDATE"), BL:IsEventRegistered("BAG_UPDATE_DELAYED"))`
printed at 15:26:14 `table: 000001698DD9DA20 true true nil` (frame exists, both events registered;
the trailing `nil` is an extra return value).

**Result (15:26:50, verbatim, after a bag action the user did not describe):** `BAG_UPDATE 3` (x4),
`BAG_UPDATE 0` (x4), `BAG_UPDATE -1` (x4), then one `BAG_UPDATE_DELAYED`. The user had been asked to (1)
move an ordinary item to another slot and (2) add or remove a keyring key, and pasted one burst without
saying which step produced it.

- **R14-event: OPEN -> PARTIAL.** `BAG_UPDATE` DOES fire with bag ID `-1` (the keyring bag) on this
  client, in the same burst as bags 3 and 0, followed by exactly one `BAG_UPDATE_DELAYED`. This
  verifies that Bagger's dirty-marking of the keyring bag (T056: `BAG_UPDATE(bag)` for
  `ns.Compat.KeyringBag()`) is driven by a real event, and that the batching design (many `BAG_UPDATE`
  mark dirty, one flush on `BAG_UPDATE_DELAYED`) matches the client's behaviour.
- **Why PARTIAL, not VERIFIED:** the audit row reads "fires with bag `-1` on a key change and on
  growth". The burst contained bags 0, 3 and -1 together, so it cannot be told whether the keyring fires
  `BAG_UPDATE` on its own when only a key is added or removed, or only as part of a multi-bag update (for
  example an item moved between bags and the keyring). Keyring growth (key count crossing a row boundary,
  `GetKeyRingSize()` growing) was not tested. The stricter reading of the row's text is used.
- **Observation:** each bag's `BAG_UPDATE` was delivered 4 times in the burst (same count for 3, 0 and
  -1). Not explained. Bagger's dirty set absorbs duplicates, so no effect is expected.
- **T041 audit: 29 VERIFIED, 0 FAILED, 2 PARTIAL (R9-render, R14-event), 1 OPEN (R14-window); 32
  rows.** Before: 29 / 0 / 1 / 2.
- **Still to run:** add or remove a single key with nothing else moving and report whether
  `BAG_UPDATE -1` prints; keyring growth if feasible.
- **Still blocked:** T039 by row 19; T041 by R14-window, R9-render (row 19) and the R14-event isolated
  case; T045 by rows 19, 28, 29 and the R14 items. No other row changed; no task ticked. Issues #54,
  #48, #50 stay open.

## Row 29 passed and T045 completed, 2026-12-18

Docs only; no code changed. Client 1.60.1, ruRU, addon on current `main` (3ecfe22, after PR #174).

**Evidence (row 29):** the user's own words in chat, asked "with the inventory full: with the button off did the window fit on screen at the default scale and what did `/bagger debug` report; with the button on, did it fit and what did `/bagger debug` report?": "Both fit, under 50ms". Row 29 is PASS: with a full inventory the window fit on screen in both states (button off and on) and `/bagger debug` reported a last full refresh under 50 ms in both (SC-001, SC-002). Limits: the exact refresh values were not given; no screenshot. Context: the earlier full-inventory reading was 3.69 ms with the button off (see "Full inventory results, 2026-12-18").

**T045 table (37 rows): PASS 37, PARTIAL 0, NOT TESTED 0.**

### Re-run of the offline checks, 2026-12-18 (after the keyring, slot-frame and money tasks)

The PR #149 run predates later code changes, so the checks were repeated on `main` at 3ecfe22.

| Check | Result | Verdict |
|---|---|---|
| `luacheck .` | 0 warnings / 0 errors in 28 files | PASS |
| `busted` | 241 successes / 0 failures / 0 errors / 0 pending | PASS |
| FR-006 grep exactly as in tasks.md (`grep -rnE "UseContainerItem\|PickupContainerItem\|SplitContainerItem\|DeleteCursorItem\|EquipItemByName\|UseItemByName\|SendMail\|PickupMerchantItem" --include=*.lua --exclude-dir=specs --exclude-dir=tests --exclude-dir=.claude --exclude-dir=.specify .`) | Empty output, exit code 1 (no matches) | PASS |
| Globals (Principle V) | `.luacheckrc` allows only `BaggerFrame`, `BaggerDB`, `SLASH_BAGGER1`, `SlashCmdList`, `UISpecialFrames` (luacheck clean); named frames are `BaggerItemButtonN` and `BaggerMoneyFrame` only; `_G` is only read (`Compat.lua:32`, `UI/ItemButtons.lua`, `UI/Frame.lua`, `UI/Legend.lua`), never assigned | PASS |
| `OnUpdate` | Only `Inventory.lua:215-216`, the self-removing fallback | PASS |
| Combat guards | `InCombatLockdown` guards in `Inventory.lua:158`, `UI/Frame.lua:173`, `UI/ItemButtons.lua:65, 83, 108, 143` (same structure as the PR #149 review; the combat rows 11, 12, 13, 28, 36 are PASS in game) | PASS |
| Bag IDs outside `Compat.lua` | No literal bag ID or `-2`/keyring constant outside `Compat.lua` (grep) | PASS |
| Locale key parity | enUS 15 matches in the grep = 14 keys + the `__index` metatable line; ruRU 13: the only difference is `TITLE`, left to fall back on purpose | PASS |

**Violations found: none. No code changed.**

### Task status

- **T045: COMPLETE.** Criteria: §1 met by the re-run (luacheck 0 warnings, busted green), all 37 rows of §4 PASS (row 21 with other addons disabled, SC-005, PASS on the batch statement), FR-006 grep has no matches. Ticked in `tasks.md`; issue #54 closes with its PR.
- **T041: not complete.** The two R14 audit items (R14-window: the function or control that opens the default keyring window; R14-event: isolated key add/remove and keyring growth) are research follow-ups owned by T041 (#50), **not rows of quickstart §4**. Issue #50 stays open.

## Keyring window result (R14-window), 2026-12-18

Docs only; no code changed. Client 1.60.1, build 71542, ruRU.

**Evidence:** the user's own words in chat, asked "which key or button opens the default keyring window, and does Bagger keep it hidden?": first "`B` opens all bags"; then, asked whether `B` also opens the keyring: "`B` opens the keyring too, Bagger hides it".

**Result: R14-window OPEN -> VERIFIED.** On this client the open-all-bags key (`B`) opens the default keyring window together with the bags (the game's own open-all path), and Bagger hides the default keyring window (the Bagger window is shown instead). Row 35 stays PASS; the control it did not name is `B`.

**Mechanism (code reading, not an in-game result):** `ToggleKeyRing` does not exist on this client (R14-togglekeyring), so it is not hooked. `B` calls the game's open-all path; `ToggleAllBags` is in `Hooks.HOOK_NAMES` with the "toggle" action (`Logic/Hooks.lua`), so `UI/Frame.lua` `onHook` toggles `BaggerFrame` and then runs `closeDefaultContainers()`. That hide step calls `Hooks.ShouldHideDefault` with `ns.Compat.KeyringBag()` (-1 here) and hides the `ContainerFrameN` whose bag ID is the keyring bag (`ContainerFrame2`, per the earlier diagnostic). Frames shown after the hook ran are caught by the `OnShow` hook added in `watchDefaultContainers()` (immediate re-check plus one on the next frame via `C_Timer.After(0)`). Which of these two paths hid the window in the user's run was not observed.

**Limits:** no screenshot; whether a separate keyring button or key binding exists was not reported; whether the default window flashes briefly before being hidden was not reported; only the `B` route was named.

**T041 audit (32 rows): 31 VERIFIED, 0 FAILED, 1 PARTIAL (R14-event), 0 OPEN.** Before: 30 / 0 / 1 / 1. T041 stays unticked and issue #50 stays open: R14-event is PARTIAL (a stand-alone key add/remove and keyring growth were not isolated). Remaining choice for the user: accept R14-event as PARTIAL-with-limit and close T041, or run the single isolated key add/remove test first.

## T041 completed with R14-event accepted as PARTIAL, 2026-12-18

Docs only; no code changed.

**Decision (the user's own words in chat, 2026-12-18)**, answering "accept R14-event as PARTIAL with its limit and close T041, or run the isolated key add/remove test first?": "Accept R14-event as partial and close T041".

**Residual limit of R14-event (PARTIAL):** a stand-alone key add/remove and keyring growth (`GetKeyRingSize()` growing) were not isolated. What is known: `BAG_UPDATE` fires with bag `-1` on this client, in a multi-bag burst (bags 3, 0 and -1, then one `BAG_UPDATE_DELAYED`; see "BAG_UPDATE keyring listener, 2026-12-18"); the user did not say which step caused the burst.

**Why the limit is acceptable (code reading, not an in-game result):** in `Inventory.lua`, `Inventory.OnEvent` calls `markDirty(arg1)` on every `BAG_UPDATE`; `markDirty` accepts the keyring bag because `isTrackedBag` returns true for `ns.Compat.KeyringBag()`; the next `BAG_UPDATE_DELAYED` runs `Inventory.Flush`, which rescans every dirty bag once and requests one re-layout. So any flush that follows a `BAG_UPDATE` for bag `-1` rescans the keyring. Whether the client sends that `BAG_UPDATE` for a lone key change or for growth is the part not shown in game.

**T041 criteria check:** every VERIFY IN-GAME item of R1-R14 has an outcome in the audit table (32 rows); none FAILED, so no `Compat.lua` fallback needed adjusting and none was changed.

**Final T041 audit counts (32 rows): 31 VERIFIED, 0 FAILED, 1 PARTIAL (R14-event, accepted with its limit), 0 OPEN.**

- **T041: COMPLETE.** `tasks.md` ticked; issue #50 closes with the PR that records this.

## Row 38 passed (AddOns list category), 2026-12-25

Docs only; no code changed. Row 38 was added after this feature was completed, with the `## Category` line in `Bagger.toc`.

| # | Scenario | Result | Evidence |
|---|---|---|---|
| 38 | Bagger is listed under "Bags & Inventory" in the AddOns list | PASS | 2026-12-25 user statement in chat, asked "is Bagger listed under "Bags & Inventory"?": "Yes, it's listed" |

So this client supports `## Category` in the `.toc`, and the changelog entry stays.

**Limits:** no screenshot; the client build, the full restart and loading without errors were not mentioned separately in the answer.
