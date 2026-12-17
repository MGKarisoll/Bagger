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

- **Verified in game (2026-12-17)**: `C_Container` exists. The container, quest-info and cooldown functions resolve through it, so `Compat` uses the `C_Container` paths on this build.

## R3. Item class / subclass IDs and quality (FR-012a)

- **Decision**: Get the class and subclass with `GetItemInfoInstant(itemID)` (returns 6 and 7 are
  `classID` and `subclassID`). It reads client-side DB data and never needs a server round trip.
  Get quality from the container slot info (`quality` / 4th legacy return). Fallback when
  `GetItemInfoInstant` is missing: returns 12 and 13 of `GetItemInfo(link)`. If those are also nil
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
  `tinsert(UISpecialFrames, "BaggerFrame")`. Only carried-inventory bags (0 to `NUM_BAG_SLOTS`) are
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
- **Pool size and the in-combat bag-swap limit**: The pool holds `(NUM_BAG_SLOTS + 1) × 36`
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

- **Verified in game (2026-12-17)**: `BAG_UPDATE_DELAYED`, `GET_ITEM_INFO_RECEIVED`, `QUEST_ACCEPTED` and `QUEST_REMOVED` register without error; `C_Timer.After` and `debugprofilestop` exist. Item-button helpers: `SetItemButtonTexture`, `SetItemButtonCount`, `SetItemButtonDesaturated`, `SetItemButtonQuality` and `CooldownFrame_Set` exist; `ContainerFrame_UpdateCooldown` is **missing**, so T020 must update cooldowns through `ns.Compat.GetCooldown` and `CooldownFrame_Set`.

## R8. Category colours and marking style (FR-009, FR-013)

- **Decision**: Each item gets a 3 px coloured stripe on the left edge of its slot, plus a coloured
  section header. This replaces a full border, which is the shape the game uses for item quality.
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
- **Rationale**: Two cues (shape and hue) satisfy FR-013. A stripe leaves the icon, count, cooldown
  and lock overlay unobstructed (FR-009).
- **Alternatives considered**: Tinting the whole icon was rejected because it hides the icon and the
  lock desaturation. A full coloured border was rejected because it collides with the quality
  border.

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
  stripe. The legend has one row explaining it. Dimming uses no hue, so it cannot be confused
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
