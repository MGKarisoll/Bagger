---

description: "Task list for 001-combined-bag-categories"
---

# Tasks: Combined Bag with Item Categories

**Input**: Design documents from `/specs/001-combined-bag-categories/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/ (ui-window.md, modules.md, saved-variables.md), quickstart.md

**Tests**: Included. The constitution's workflow gate requires `busted` unit tests for every pure
module (`Logic/*`) and an in-game manual checklist (quickstart.md §4). No automated tests
exist for API-bound modules; those are covered by the in-game checklist.

**Organization**: Tasks are grouped by user story so each story can be implemented and tested on its own.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: The user story the task belongs to (US1, US2, US3)
- Paths are relative to the repository root. The repo root is the addon folder; tests in `tests/`.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Addon skeleton, tooling and test harness.

- [x] T001 Create the folder structure from plan.md § Source Code: `Locale/`, `Logic/`, `UI/` at the repo root (which is the addon folder), `tests/helpers/`, `tests/unit/`
- [x] T002 Create `Bagger.toc` with `## Title: Bagger`, `## Version: 0.1.0`, `## SavedVariables: BaggerDB` (contracts/saved-variables.md), a placeholder `## Interface:` line with a `TODO(INTERFACE_VERSION)` comment (research R1; T015a replaces it with the real value), and the load order: `Locale/enUS.lua`, `Locale/ruRU.lua`, `Logic/Categories.lua`, `Logic/Classifier.lua`, `Logic/Layout.lua`, `Logic/DB.lua`, `Compat.lua`, `Inventory.lua`, `UI/Frame.lua`, `UI/ItemButtons.lua`, `UI/Sections.lua`, `UI/Legend.lua`, `UI/Money.lua`, `Core.lua`
- [x] T003 [P] Create `.luacheckrc` with `std = "lua51"`, `globals = { "BaggerFrame", "BaggerDB", "SLASH_BAGGER1", "SlashCmdList", "UISpecialFrames" }` and a `read_globals` list of every WoW API the plan uses (`C_Container`, `C_Timer`, `CreateFrame`, `GetBuildInfo`, `GetLocale`, `GetMoney`, `GetItemInfo`, `GetItemInfoInstant`, `GetContainerNumSlots`, `GetContainerItemInfo`, `GetContainerItemLink`, `GetContainerItemQuestInfo`, `GetContainerItemCooldown`, `GetContainerNumFreeSlots`, `GetRealmName`, `UnitName`, `InCombatLockdown`, `hooksecurefunc`, `MoneyFrame_Update`, `MoneyFrame_SetType`, `NUM_BAG_SLOTS`, `NUM_CONTAINER_FRAMES`, `UIParent`, `GameTooltip`, `SetItemButtonTexture`, `SetItemButtonCount`, `SetItemButtonDesaturated`, `SetItemButtonQuality`, `CooldownFrame_Set`, `ContainerFrame_UpdateCooldown`, `debugprofilestop`, `GetTime`, `tinsert`, `wipe`); add any other Blizzard global the code reads directly (lookups through `_G[name]`, such as the T023 hook-target checks, need no entry); exclude `tests/` from WoW globals and allow `busted` std there
- [x] T004 [P] Create `.busted` with `return { default = { ROOT = { "tests/unit" }, pattern = "_spec" } }` (research R11)
- [x] T005 [P] Create `tests/helpers/load.lua` exposing `load(relPath, ns)` that reads `<relPath>` from the repo root with `loadfile` and calls the chunk with `("Bagger", ns)` as varargs, returning `ns` (plan.md § tests/helpers)
- [x] T006 [P] Create `CHANGELOG.md` with an `## [Unreleased]` section for 0.1.0

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Locale tables, the category definitions, the API shim and the saved-variables module that every story builds on.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

### Tests for Foundational (write first, they must fail)

- [x] T007 [P] Write `tests/unit/categories_spec.lua`: the six keys of `data-model.md` Category.key are unique and exactly `QUEST, JUNK, EQUIPMENT, CONSUMABLE, CRAFTING, MISC`; `data-model.md` Category.precedence and Category.order are each a permutation of 1–6 with the listed values; `ns.Categories.list` is sorted by `order`; `Lookup(classID, nil)` returns the mapped key for every classID 0–15 per data-model.md class table; unknown classID (e.g. 99) and nil return `"MISC"`; a `[classID] = { default = KEY, [subclassID] = KEY }` entry honours the subclass override; each `data-model.md` Category.color is in 0–1 and has a Euclidean RGB distance ≥ 20 (on a 0–255 scale) from every quality colour listed in research R8 (qualities 0–7, heirloom included)
- [x] T008 [P] Write `tests/unit/db_spec.lua`: `ns.DB.Migrate(nil)` returns a table whose `data-model.md` WindowSettings `BaggerDB.version` equals 1 and has an empty `chars` table; migrating an existing v1 table keeps unknown keys; `ns.DB.CharKey("Realm","Name") == "Realm-Name"`; a `chars[key].position` failing validation (non-number, NaN or infinite `x`/`y`, unknown anchor point, per `data-model.md` WindowSettings.position) is reported invalid by `ns.DB.ValidPosition` so callers fall back to the default (contracts/saved-variables.md § Rules)

### Implementation for Foundational

- [x] T009 [P] Create `Locale/enUS.lua` defining `ns.L` with keys `TITLE`, `CAT_QUEST`, `CAT_EQUIPMENT`, `CAT_CONSUMABLE`, `CAT_CRAFTING`, `CAT_MISC`, `CAT_JUNK`, `EMPTY`, `FREE_SLOTS` (`"%d/%d"`), `LEGEND`, `SPECIALTY_SLOT` (contracts/ui-window.md § Localized strings), with a metatable that returns the key for any missing entry
- [x] T010 [P] Create `Locale/ruRU.lua` overriding the same keys in Russian only when `GetLocale() == "ruRU"`
- [x] T011 [P] Implement `Logic/Categories.lua` per contracts/modules.md § `ns.Categories`: the six categories with `data-model.md` Category.key, Category.precedence, Category.order, Category.color (palette from research R8 converted to 0–1) and Category.labelKey; `list` sorted by order; `byKey`; the class table from data-model.md accepting `[classID] = KEY` or `{ default = KEY, [subclassID] = KEY }`; `Lookup(classID, subclassID)` returning `"MISC"` for nil or unlisted input. No WoW API calls. Makes T007 pass
- [x] T012 [P] Implement `Logic/DB.lua` per contracts/modules.md § `ns.DB` and contracts/saved-variables.md: `Migrate(db)` (nil → `{ version = 1, chars = {} }`, sets `data-model.md` WindowSettings.version and creates an empty `data-model.md` WindowSettings.chars when missing, keeps unknown keys), `CharKey(realm, name)`, `ValidPosition(pos)` checking `data-model.md` WindowSettings.position fields, and `DEFAULT_POSITION` (`BOTTOMRIGHT`, `BOTTOMRIGHT`, -60, 120). No WoW API calls. Makes T008 pass
- [x] T013 [P] Implement `Compat.lua` per contracts/modules.md § `ns.Compat` and research R2–R4: `GetNumSlots(bag)`, `GetSlotFacts(bag, slot)` returning an ItemFacts table (`data-model.md` ItemFacts.itemID, ItemFacts.link, ItemFacts.texture, ItemFacts.count, ItemFacts.quality, ItemFacts.locked, ItemFacts.classID, ItemFacts.subclassID, ItemFacts.isQuestItem, ItemFacts.questID) or nil for an empty slot, `GetCooldown(bag, slot)`, `GetBagFamily(bag)` (second return of `C_Container.GetContainerNumFreeSlots` or the legacy `GetContainerNumFreeSlots`; 0 for the backpack, when neither exists, and when the function returns a nil family, research R13), and the diagnostic booleans `HasContainerAPI`, `HasInstantInfo`, `HasQuestInfo`, `HasBagFamily`. Prefer `C_Container.*` when present, else the legacy globals; get class/subclass from `GetItemInfoInstant` (returns 6/7) else `GetItemInfo` (returns 12/13) else nil (pending, `data-model.md` ItemFacts.classID); if no quest-info API exists, leave `isQuestItem = false` and `questID = nil`
- [x] T014 Create `Core.lua` skeleton: a single event frame, `ADDON_LOADED` for `"Bagger"` runs `BaggerDB = ns.DB.Migrate(BaggerDB)` before anything reads it (contracts/saved-variables.md § Rules), `PLAYER_LOGIN` runs the modules' login steps in one explicit ordered list kept in `Core.lua` (empty for now; T025 fills it), and `/bagger` (`SLASH_BAGGER1`) with a `debug` subcommand printing `GetBuildInfo()` (incl. interface number) and the `ns.Compat` diagnostic booleans, plus any T023 hook targets missing on this build and the duration of the last full refresh in ms (`ns.UI.lastRefreshMs`, set by T022) (contracts/modules.md § Slash command)
- [x] T015 Run `luacheck .` and `busted` (quickstart.md §1); fix until both are clean
- [x] T015a In-game API gate, before any Phase 3 work (needs only the game client, not the addon): ask the user to run every `/run` line of quickstart.md §3 and record each result in `specs/001-combined-bag-categories/research.md` under its R-item; set the real `## Interface:` value in `Bagger.toc` from the `GetBuildInfo()` result and remove the `TODO(INTERFACE_VERSION)` comment there. Stop and raise with the user before continuing if: `Template protected` prints `true` (research R6 § Window in combat; record the decision in plan.md Complexity Tracking); or `GetItemInfoInstant` is missing and `GetItemInfo` prints `nil nil` (no class-ID path, blocks US2); or `ContainerFrameItemButtonTemplate` or `SmallMoneyFrameTemplate` cannot be created

**Checkpoint**: Foundation ready. `busted` passes for Categories and DB; T015a has recorded the client's API facts and the real `## Interface:` value; the addon loads in game with no errors and `/bagger debug` prints build and Compat facts.

---

## Phase 3: User Story 1 - One combined bag window (Priority: P1) 🎯 MVP

**Goal**: One movable window shows every slot of the backpack and equipped bags, opened/closed by every standard bag trigger, with all default item interactions working in and out of combat, a free-slot counter that leaves out specialty-bag slots, the window opening and closing wherever the game opens and closes the default bags, and a per-character saved position.

**Independent Test**: With several bags equipped, open bags by key, open-all key and bag-slot click; every item appears exactly once in a single window, no default bag frame shows, items can be used/moved/split/linked in and out of combat, Escape closes it, and swapping a bag changes the slot count, the window opens and closes with a vendor, and empty specialty-bag slots are dimmed and not counted (quickstart.md §4 rows 1–4, 11, 13, 15–18, 21–24).

### Tests for User Story 1 (write first, they must fail)

- [x] T016 [P] [US1] Write `tests/unit/layout_spec.lua` for the US1 layout path: `ns.Layout.ColumnsFor(n)` follows data-model.md § Layout (8 for small `n` including 0 and 1–6, never more than 25, and 25 for `n = 180`); `Compute` with `ns.Layout.DEFAULTS` on a single 180-slot section returns `width ≤ 1000`, `height ≤ 620` and `scale == 1`; a 220-slot worst case (six 1-slot sections plus one 214-slot section, `height` ≈ 697 by the data-model.md § Layout height formula) gives `scale < 1` and `height × scale ≤ 620`; `ns.Layout.Compute` with a single section of N slots returns N positions in bag order (bag asc, slot asc, per `data-model.md` CategorySection.slots), wraps at `columns`, and returns `width`/`height` covering every position; 0 slots yields a valid minimal size; `ns.Layout.Group` puts empty slots in an `EMPTY` section with `data-model.md` BagSlot.specialty `false` slots first and `true` slots after them, each group in bag order (FR-014)

### Implementation for User Story 1

- [x] T017 [US1] Implement `Logic/Layout.lua` `ColumnsFor(totalSlots)` and `Compute(sections, opts)` per contracts/modules.md § `ns.Layout` and data-model.md § Layout (`opts = { columns, cell, gap, headerHeight, padding, maxHeight }`, each optional: `columns` defaults to `ColumnsFor(total)`, the rest to `ns.Layout.DEFAULTS`; returns `positions`, `headers`, `width`, `height` and `scale = min(1, maxHeight / height)`; each section starts a new row under its header; sections whose `data-model.md` CategorySection.visible is false are skipped). Provide a minimal `Group(slots)` that, for now, returns one section with all occupied slots plus an `EMPTY` section ordered general-purpose slots first, then specialty slots, each in bag order (`data-model.md` CategorySection.slots, FR-014); US2 replaces the occupied part. No WoW API calls. Makes T016 pass
- [x] T018 [US1] Implement `Inventory.lua` slot table and scanning: `ns.Inventory.slots` keyed by `(bag, slot)` holding BagSlot records (`data-model.md` BagSlot.bag limited to 0..`NUM_BAG_SLOTS`, BagSlot.slot ≥ 1, BagSlot.specialty, BagSlot.facts nil for empty, BagSlot.pending, BagSlot.button); `ScanBag(bag)` using `ns.Compat.GetNumSlots`/`GetSlotFacts` and setting BagSlot.specialty for every slot of the bag from `ns.Compat.GetBagFamily(bag) ~= 0` on each scan, so a swapped bag is picked up; `ScanAll()`; `ns.Inventory:FreeAndTotal()` counting only slots whose BagSlot.specialty is false, for both numbers (data-model.md § Free-slot count, FR-005)
- [x] T019 [US1] Add event handling and batching to `Inventory.lua` per research R7: `BAG_UPDATE(bag)` marks bags 0..`NUM_BAG_SLOTS` dirty; `BAG_UPDATE_DELAYED` flushes (rescan dirty bags → `ns.UI:Refresh(dirty)`); if `BAG_UPDATE_DELAYED` cannot be registered, flush via `C_Timer.After(0, …)` when `C_Timer` exists, else a self-removing one-frame `OnUpdate`; `ITEM_LOCK_CHANGED` and `BAG_UPDATE_COOLDOWN` re-read the affected slots' facts and call `ns.UI:RefreshButtons(affected)` only (T031 adds re-classification on unlock); `PLAYER_REGEN_ENABLED` runs a pending re-layout
- [x] T020 [P] [US1] Implement `UI/ItemButtons.lua` per research R6: create one hidden bag-holder frame per carried bag with `SetID(bag)`, and at `PLAYER_LOGIN` (out of combat) pre-create a pool of `(NUM_BAG_SLOTS + 1) × 36` `ContainerFrameItemButtonTemplate` buttons, growing it out of combat if a bag reports more than 36 slots (research R6 § Pool size); `ns.ItemButtons.Acquire(bag, slot)` binds a button to its holder and `SetID(slot)`; `ns.ItemButtons.Update(button, slotRecord)` sets icon, count, quality border, lock desaturation and cooldown via `ns.Compat.GetCooldown`, calling each Blizzard helper only if it exists (quickstart.md §3): without `SetItemButtonQuality` the quality border is left as the template draws it; without `CooldownFrame_Set` the cooldown is set with the button cooldown frame's own `SetCooldown(start, duration)`; `Update` also shows a black 55%-alpha overlay texture over the slot when the slot is empty and `data-model.md` BagSlot.specialty is true, and hides it otherwise (contracts/ui-window.md § Item button, research R13) — combat-safe (no `SetPoint`/`Show`/`Hide` on the button itself when `InCombatLockdown()`; the overlay and stripe are plain textures and may change in combat)
- [x] T021 [US1] Implement `UI/Frame.lua`: global `BaggerFrame` (movable, clamped, `RegisterForDrag("LeftButton")`), title bar with `ns.L.TITLE` and a close button, a content area, and a footer with the free-slot text `ns.L.FREE_SLOTS` from `ns.Inventory:FreeAndTotal()` (general-purpose slots only, FR-005); `tinsert(UISpecialFrames, "BaggerFrame")` for Escape (FR-002)
- [x] T022 [US1] Implement `ns.UI:Show()`, `:Hide()`, `:Toggle()`, `:Refresh(dirty)` and `:RefreshButtons(slots)` in `UI/Frame.lua` per contracts/modules.md § `ns.UI`: `Refresh` calls `ns.Layout.Group`/`Compute` and positions buttons, resizes the frame and applies `BaggerFrame:SetScale(layout.scale)` only when not `InCombatLockdown()`, and records how long a full refresh took in `ns.UI.lastRefreshMs` using `debugprofilestop()` when it exists (SC-002); otherwise sets `layoutPending` and only refreshes button visuals (FR-014a); every `Refresh`, in or out of combat, also updates the footer free-slot text from `ns.Inventory:FreeAndTotal()` (FR-005); slots beyond the current total capacity are hidden out of combat (US1-5); `Refresh` also runs while the window is hidden, so the layout is always current and `Show` does no layout work — opening in combat shows buttons that are already positioned (quickstart.md §4 row 13); `Show`/`Hide`/`Toggle` check `BaggerFrame:IsProtected() and InCombatLockdown()` and, if true, defer to `PLAYER_REGEN_ENABLED` instead of erroring (research R6 § Window in combat)
- [x] T023 [US1] Add bag-opening hooks to `UI/Frame.lua` per research R5 and contracts/ui-window.md § Open / close triggers: `hooksecurefunc` post-hooks on each of `ToggleBackpack`, `ToggleBag`, `OpenBag`, `OpenBackpack`, `OpenAllBags`, `ToggleAllBags`, `CloseBackpack`, `CloseBag`, `CloseAllBags` that exists (`if type(_G[name]) == "function"`), recording any missing ones for `/bagger debug`; each hook applies one action — toggle for `ToggleBackpack`, `ToggleBag`, `ToggleAllBags`; show for `OpenBag`, `OpenBackpack`, `OpenAllBags`; hide for `CloseBag`, `CloseBackpack`, `CloseAllBags` — with two rules from contracts/ui-window.md § Hook behaviour: on a build without `ToggleAllBags`, `OpenAllBags(forceOpen)` toggles unless `forceOpen` is truthy; and nested calls are coalesced by remembering the window's shown state at the first hook of a `GetTime()` tick and computing every later hook in that tick from that remembered state, so the outermost call (which fires last) decides and one key press never toggles twice. Track who opened the window (FR-002a): on a hidden-to-shown change set `openedByGame` to true when the deciding hook was a show action and to false when it was a toggle or `/bagger`; a hide action from a `Close*` hook hides the window only while `openedByGame` is true; Escape, the close button, a toggle and `/bagger` always hide; any hide clears the flag. After each hook, hide any default `ContainerFrame1..NUM_CONTAINER_FRAMES` showing bags 0..`NUM_BAG_SLOTS`; bank bag IDs are ignored; never overwrite a Blizzard global
- [x] T024 [US1] Add position save/restore to `UI/Frame.lua` (FR-007, research R10): on `OnDragStop` store `point, relativePoint, x, y` into `BaggerDB.chars[ns.DB.CharKey(GetRealmName(), UnitName("player"))].position` (`data-model.md` WindowSettings.chars, keyed `"Realm-Name"`, and WindowSettings.position); on `PLAYER_LOGIN` restore it, falling back to `ns.DB.DEFAULT_POSITION` when `ns.DB.ValidPosition` fails; read the position with `GetPoint()` and restore it with `SetPoint()` after the layout scale is set (data-model.md § Layout), and re-apply it whenever `Refresh` changes the scale
- [x] T025 [US1] Wire US1 in `Core.lua`: fill the `PLAYER_LOGIN` step list from T014 in this order: create holders and button pool, build the frame, run `ns.Inventory.ScanAll()`, run a first `ns.UI:Refresh()` so every button is positioned before the window is ever opened (if `InCombatLockdown()` is true after a `/reload` in combat, this sets `layoutPending` and runs on `PLAYER_REGEN_ENABLED`), then register inventory events; `/bagger` with no argument calls `ns.UI:Toggle()`
- [x] T026 [US1] Run `luacheck .` and `busted`; then confirm `/bagger debug` agrees with the T015a results and run quickstart.md §4 rows 1–4, 11, 13, 15–18, 21–24 in game; if row 22 or 23 fails because the game opens bags with a bare `OpenAllBags()` (contracts/ui-window.md § Hook behaviour), stop and raise it with the user; record results (and any failing VERIFY IN-GAME item) in `specs/001-combined-bag-categories/research.md`

**Checkpoint**: User Story 1 is fully usable on its own: a single combined bag (items in one ungrouped section plus Empty) replacing the default bags.

---

## Phase 4: User Story 2 - Item categories with colour marking (Priority: P2)

**Goal**: Each item is classified into exactly one of six categories by numeric IDs, quality and quest flags; items are grouped into coloured, labelled sections in the fixed display order, marked with a category corner brackets, with a legend; pending items fall to Miscellaneous and are reclassified when info arrives.

**Independent Test**: Carry at least one item of each category (including a grey weapon and a quest-starter item of a non-quest class), open the window: each item is in the right section with the right bracket colour, empty categories are hidden, the legend lists all six, and items re-sort out of combat after looting during combat (quickstart.md §4 rows 5–10, 12, 20).

### Tests for User Story 2 (write first, they must fail)

- [x] T027 [P] [US2] Write `tests/unit/classifier_spec.lua` covering data-model.md § Classification rules 1–5 in order: `isQuestItem = true`, non-nil `questID`, and `classID == 12` each → `QUEST` (even with `quality == 0`); grey (`quality == 0`) sword → `JUNK, false` (FR-010); grey item with nil `classID` → `JUNK, true`, and the same item once `classID == 12` is known → `QUEST, false`; nil `classID` (with non-zero quality) → `MISC, true`; every classID 0–15 → its table key with `isPending == false`; unknown classID 99 → `MISC` (FR-012b); an empty table and a table with all fields nil never raise. Inputs use `data-model.md` ItemFacts.classID, ItemFacts.subclassID, ItemFacts.quality, ItemFacts.isQuestItem, ItemFacts.questID
- [x] T028 [P] [US2] Extend `tests/unit/layout_spec.lua` for `ns.Layout.Group(slots)`: sections come out in display order QUEST, EQUIPMENT, CONSUMABLE, CRAFTING, MISC, JUNK (`data-model.md` Category.order), then `EMPTY` last (`data-model.md` CategorySection.key); categories with no slots are omitted, and so is `EMPTY` when there are no empty slots of either kind, while it stays when only specialty slots are empty (`data-model.md` CategorySection.visible); within a section slots keep bag order, and `EMPTY` still lists general-purpose slots before specialty slots; the worst case from data-model.md § Layout (180 slots: six sections with 1 slot each, one with 174) gives `width ≤ 1000`, `height ≤ 620` and `scale == 1`

### Implementation for User Story 2

- [x] T029 [P] [US2] Implement `Logic/Classifier.lua` `Classify(facts) -> key, isPending` per contracts/modules.md § `ns.Classifier` and data-model.md § Classification, using `ns.Categories.Lookup`; guard every field so it never errors. No WoW API calls. Makes T027 pass
- [x] T030 [US2] Replace the placeholder `Group` in `Logic/Layout.lua` with category grouping per data-model.md § CategorySection and contracts/modules.md § `ns.Layout` (sections keyed by `data-model.md` CategorySection.key, ordered by `data-model.md` Category.order, EMPTY last, empty categories omitted; each section's `data-model.md` CategorySection.slots kept in bag order, bag asc then slot asc; the `EMPTY` ordering from T017 — general-purpose slots first, then specialty slots — is kept). Makes T028 pass
- [x] T031 [US2] Classify slots in `Inventory.lua`: on scan set `data-model.md` BagSlot.category and BagSlot.pending from `ns.Classifier.Classify(facts)`; while `facts.locked` is true keep the previous category, but classify normally when there is none (a slot filled while already locked), and also when the slot's `itemID` differs from the one that was classified, so no occupied slot is ever left without a category or with a previous item's category; on `ITEM_LOCK_CHANGED` for a slot that is now unlocked, re-classify it and request `ns.UI:Refresh` if the category changed (data-model.md § BagSlot state transitions, FR-008); handle `GET_ITEM_INFO_RECEIVED` by re-reading facts for pending slots with that itemID and, if the category changed, requesting `ns.UI:Refresh` (FR-011); register `GET_ITEM_INFO_RECEIVED`, `QUEST_ACCEPTED` and `QUEST_REMOVED` with `pcall`, skipping any that fail, and rescan quest flags on the quest events
- [x] T032 [P] [US2] (header pool removed by T048) Implement `UI/Sections.lua`: a pool of header FontStrings; `ns.Sections:Apply(layout)` places one `data-model.md` CategorySection.header per visible section at `layout.headers[key]`: text `ns.L[labelKey]` coloured with `data-model.md` Category.color; the EMPTY header is uncoloured with text `ns.L.EMPTY`, hides unused headers — only outside combat
- [x] T033 [US2] Add the category stripe to `UI/ItemButtons.lua` per research R8 and contracts/ui-window.md § Item button: a 3 px texture on the button's left edge on the `OVERLAY` layer below count/cooldown, coloured with the slot's `data-model.md` Category.color, hidden for empty slots; updated in `Update()` so it changes in combat (FR-009, FR-013, FR-014a)
- [x] T034 [US2] Update `ns.UI:Refresh` in `UI/Frame.lua` to call `ns.Sections:Apply` with the computed layout and include header heights in the frame size; add the `?` toggle button to the title bar, with `ns.L.LEGEND` as its tooltip, calling `ns.Legend:Toggle()` (FR-012)
- [x] T035 [P] [US2] Implement `UI/Legend.lua` per contracts/ui-window.md § Legend: a panel anchored to `BaggerFrame`, titled `ns.L.LEGEND`, listing `ns.Categories.list` with a colour swatch and `ns.L[labelKey]` each, then one row with a dimmed slot swatch and `ns.L.SPECIALTY_SLOT`, hidden by default, not persisted, with `ns.Legend:Toggle()` for the `?` button added in T034 (FR-012). Touches only `Legend.lua`
- [x] T036 [US2] Run `luacheck .` and `busted`; then quickstart.md §4 rows 5–10, 12, 20 in game

**Checkpoint**: User Stories 1 and 2 both work; items are grouped and colour-marked.

---

## Phase 5: User Story 3 - Gold display (Priority: P3)

**Goal**: The footer shows the character's money in gold/silver/copper with coin icons, updating on every money change.

**Independent Test**: Open the window, compare money with the default UI, buy/sell at a vendor and confirm it updates; check a 0-copper character and a large-gold character (quickstart.md §4 rows 14, 19).

### Implementation for User Story 3

- [x] T037 [US3] Implement `UI/Money.lua` per research R9: create a `SmallMoneyFrameTemplate` frame anchored to the right of the `BaggerFrame` footer, call `MoneyFrame_SetType(frame, "PLAYER")` if it exists, and `ns.UI:UpdateMoney()` calling `MoneyFrame_Update(frame, GetMoney())` (FR-015); ensure the footer width keeps six-figure gold readable next to the free-slot text (edge case)
- [x] T038 [US3] Register `PLAYER_MONEY` in `Core.lua` to call `ns.UI:UpdateMoney()`, and call it from `BaggerFrame`'s `OnShow` in `UI/Frame.lua` (FR-016)
- [x] T039 [US3] Run `luacheck .` and `busted`; then quickstart.md §4 rows 14 and 19 in game

**Checkpoint**: All user stories are independently functional.

---

## Phase 6: Polish & Cross-Cutting Concerns

- [x] T040 Confirm `Bagger.toc` carries the real `## Interface:` value set in T015a and no `TODO(INTERFACE_VERSION)` comment; then run `/speckit-constitution` to record the client build and interface value in Principle I (PATCH bump 1.0.1 → 1.0.2 with a Sync Impact Report) (research R1, plan Open Verification Item 1). Never hand-edit `.specify/memory/constitution.md`
- [ ] T041 [P] Check that research.md has an outcome for every VERIFY IN-GAME item (R2–R7, R9, R13: active Compat paths, bag hook targets and behaviour including the game's own opening and closing, template name/parent-ID convention and protection, `BAG_UPDATE_DELAYED`, `SmallMoneyFrameTemplate`, the bag-family API) recorded by T015a and T026; run any missing check, and adjust `Compat.lua` fallbacks if any check failed
- [x] T042 [P] Performance pass on `Inventory.lua` and `UI/Frame.lua`: confirm no `OnUpdate` remains except the self-removing fallback, cosmetic events never trigger re-layout, and opening a full inventory shows no visible hitch: `/bagger debug` must report a last full refresh under 50 ms on a full inventory (SC-002, quickstart.md §4 row 4); record the measured value in research.md
- [x] T043 [P] Write a top-level `README.md` covering install (link the repo folder into `Interface/AddOns/Bagger`), `/bagger`, `/bagger debug`, the six categories and their colours, and how to run `luacheck` and `busted`
- [x] T044 Update `CHANGELOG.md` with the 0.1.0 feature entry and confirm `## Version: 0.1.0` in `Bagger.toc` (constitution release gate)
- [x] T045 Run the full quickstart.md validation: §1 (luacheck 0 warnings, busted green) and every row of §4, including row 21 with all other addons disabled (SC-005); also confirm FR-006 by running `grep -rnE "UseContainerItem|PickupContainerItem|SplitContainerItem|DeleteCursorItem|EquipItemByName|UseItemByName|SendMail|PickupMerchantItem" --include=*.lua --exclude-dir=specs --exclude-dir=tests --exclude-dir=.claude --exclude-dir=.specify .` and expecting no matches

---

## Phase 7: Amendment 2026-12-17 - flat layout and group toggle (FR-014, FR-017)

**Purpose**: Remove the category header names, flow the groups into one continuous grid, add a
persisted title-bar button that switches group separation on and off (spec § Clarifications,
plan § Amendment). Each task is one GitHub issue and one branch.

- [x] T046 [US2] Layout: update `tests/unit/layout_spec.lua` first (flat default: no row break or gap between sections and slots wrap continuously across sections; `separateGroups = true`: each section starts a new row `groupGap` below the previous one; `Compute` returns no `headers`; `ColumnsFor(n, separateGroups)`; new height formulas and the 180-slot examples of data-model.md § Layout), then change `Logic/Layout.lua`: `Compute` gets `opts.separateGroups`/`groupGap`, drops headers and `headerHeight`, `ColumnsFor(totalSlots, separateGroups)`, `DEFAULTS.groupGap = 6` (data-model.md § Layout, contracts/modules.md § `ns.Layout`). `Group` is unchanged
- [x] T047 [P] [US2] DB: extend `tests/unit/db_spec.lua` (schema v2: `Migrate` yields version 2, keeps unknown keys, drops a non-boolean `separateGroups` per character, keeps a boolean one; `ResolveSeparateGroups` is true only for `true`), then implement in `Logic/DB.lua` per contracts/saved-variables.md and data-model.md § WindowSettings
- [x] T048 [US2] Remove the headers: delete `UI/Sections.lua`, `tests/unit/sections_spec.lua` and the `UI/Sections.lua` line of `Bagger.toc`; drop the `ns.Sections:Apply` call and header comment in `UI/Frame.lua`'s `layoutAll`; remove `L.EMPTY` from both locale files (FR-014, contracts/modules.md). Depends on T046
- [x] T049 [US2] Group button: in `UI/Frame.lua` share the title-bar button creation with the `?` button, add the button to the left of it (`ns.L.GROUPS_BUTTON`, tooltip `ns.L.GROUPS` + `GROUPS_ON`/`GROUPS_OFF`, `LockHighlight` while on), `ns.UI:SetSeparateGroups`, `:ToggleSeparateGroups`, `UI.GetSeparateGroups` storing `BaggerDB.chars[key].separateGroups` through `charEntry` and reading it with `ns.DB.ResolveSeparateGroups`; `layoutAll` passes `separateGroups` to `Compute`; sync the button state at build time; add the four locale keys to `enUS.lua` and `ruRU.lua`. Depends on T046, T047, T048 (contracts/ui-window.md § Group button, FR-017)
- [x] T050 Run `luacheck .` and `busted`, add a `CHANGELOG.md` entry, and run quickstart.md §4 rows 25-29 (and re-run 5, 9, 10, 24) in game. Depends on T049

---

## Phase 8: Amendment 2026-12-17 - pinned Hearthstone, flat default, keyring (FR-018 to FR-021)

**Purpose**: The Hearthstone is always the first item (FR-018, research R15); the keyring is shown
in the combined window (FR-019 to FR-021, research R14). Each task is one GitHub issue and one
branch. **Already implemented, no task:** the continuous category-ordered grid by default (flat layout, FR-017,
T046-T050); the spec, contracts and quickstart wording was aligned with it in this amendment.

- [x] T051 [US2] Pinned ordering tests first: extend `tests/unit/layout_spec.lua` for `ns.Layout.PINNED_ITEMS` (initially `{ 6948 }`) and `Group` (data-model.md § Pinned items): a carried Hearthstone (`facts.itemID == 6948`, category MISC) lands in a leading `PINNED` section and not in MISC, with its `category` unchanged; several copies stay in bag order; with two pinned IDs the list order wins, then bag order; no `PINNED` section when none is carried; an empty slot is never pinned; a pending slot (nil `classID`) with `itemID` 6948 is pinned; the match is by number (a table with another ID or a name never matches); flat `Compute` puts the Hearthstone at position 1 and in separated mode it starts its own first row with no gap above; the 180-slot worst case still fits `maxHeight` with a `PINNED` section (FR-018)
- [x] T052 [US2] Implement pinned ordering in `Logic/Layout.lua`: `ns.Layout.PINNED_ITEMS = { 6948 }` and the leading `PINNED` section in `Group` per contracts/modules.md § `ns.Layout` (FR-018), plus the `ColumnsFor` worst case with 8 sections (data-model.md § Layout). No WoW API calls. Makes T051 pass. Depends on T051
- [x] T053 [US1] Keyring API gate (done 2026-12-17, client 1.60.1 build 71427, ruRU): the user ran the `/run` lines of research R14; results recorded in `specs/001-combined-bag-categories/research.md` under R14 ("Verified in game"): keyring bag `-1`, `KEYRING_CONTAINER` exists and equals `-1`, API slot count 32 but `GetKeyRingSize()` is 8 (the real size), bag family 0, `ToggleKeyRing` does not exist, `ContainerFrame2` has bag ID -1 (earlier diagnostic). The `KeyringBag()` and slot-count rules are fixed in R14. Still to verify in game in T060: how the game opens the default keyring window, `BAG_UPDATE(-1)` on key changes and keyring growth, `SetID(-1)` on a holder
- [x] T054 [US1] Keyring slot order tests, then `Group` check: extend `tests/unit/layout_spec.lua` with BagSlots whose `bag == -1` supplied last in the input array: `Group` keeps the input order (no sort by bag ID), keyring keys in MISC come after other MISC items, an empty keyring slot (`specialty == true`) lands after the general-purpose empty slots in `EMPTY`, and `FreeAndTotal`-style counting of `specialty == false` slots ignores it (data-model.md § BagSlot "Bag order"); fix `Group` in `Logic/Layout.lua` if it sorts by bag ID (FR-019). Depends on T052 (same files)
- [x] T055 [P] [US1] `Compat.lua`: add `ns.Compat.KeyringBag()` per contracts/modules.md and the R14 rule recorded by T053 (`KEYRING_CONTAINER` when it is a number and the API slot count of it is > 0, else nil; no literal fallback, no ID literal outside `Compat`); make `ns.Compat.GetNumSlots(KeyringBag())` return `min(GetKeyRingSize(), API count)` when `GetKeyRingSize` is a function returning a positive number, else the API count, so Inventory/ItemButtons need no special case; `GetBagFamily` stays as the API says (0); add `KEYRING_CONTAINER` and `GetKeyRingSize` to `read_globals` in `.luacheckrc` (and any other global read directly); `/bagger debug` in `Core.lua` prints the keyring bag ID or `none` and its slot count (FR-021, quickstart.md §4 row 37). Depends on T053
- [x] T056 [US1] `Inventory.lua`: scan the keyring bag as one more bag when `ns.Compat.KeyringBag()` is not nil, using `ns.Compat.GetNumSlots` for its slot count (8 here, not the API's 32), with BagSlot.specialty always true for it because the family API returns 0 for the keyring (data-model.md § BagSlot, R14); mark it dirty on `BAG_UPDATE(bag)` (whether it fires for -1 is verified in T060); `ns.Inventory.OrderedSlots()` returns every slot in bag order (carried bags asc, then the keyring) and is what the UI passes to `ns.Layout.Group`; `FreeAndTotal()` leaves keyring slots out (FR-005, FR-019). Depends on T055 and T054
- [x] T057 [P] [US1] `UI/ItemButtons.lua`: bag holder with `SetID(KeyringBag())` and enough pool buttons for the keyring's real size (`ns.Compat.GetNumSlots(KeyringBag())`: 8 here; it may grow as keys are added, so the pool grows out of combat when the keyring reports more than are available, R6, R14); `Update` dims an empty keyring slot like a specialty slot (FR-019, FR-014); combat-safe as before. Depends on T055
- [x] T058 [US1] `UI/Frame.lua` hooks: do NOT post-hook `ToggleKeyRing` (it does not exist on this client, R14); keep the `type(_G[name]) == "function"` check so a missing function is recorded for `/bagger debug` and ignored; treat `ToggleBag`/`OpenBag`/`CloseBag` with the keyring bag ID as bag triggers; because the game's way of opening the keyring is not known, hide the default `ContainerFrameN` whose bag ID is `ns.Compat.KeyringBag()` after each hook and whenever it is shown (`HookScript` `OnShow` on the existing frames), so the default keyring window never stays open next to Bagger; only outside protected paths as for bags 0..`MaxBag()`; nothing is hooked or hidden when `KeyringBag()` is nil; update the hook-target list of T023 and contracts/ui-window.md only if reality differs (FR-020, R14). Depends on T055
- [x] T059 [US1] Wire the amendment: `UI/Frame.lua` builds the layout input with `ns.Inventory.OrderedSlots()`, so `ns.Layout.Group` shows pinned items first and the keyring last (T052, T054, T056), acquires buttons for keyring slots (T057), and the free-slot footer and legend stay correct (the legend's dimmed-slot row already covers the keyring); `Core.lua` login steps in the existing order. Run `luacheck .` and `busted`. Depends on T052, T056, T057, T058
- [x] T060 [US2] In-game verification (done 2026-12-18, results in research.md "Checklist batch results, 2026-12-18"; R14-window and R14-event remain open follow-ups): quickstart.md §4 rows 30-37 and re-run 5, 9, 24, 25, 26; record results and any failing VERIFY IN-GAME item (R14) in `specs/001-combined-bag-categories/research.md`; add the `CHANGELOG.md` entries for the shipped behaviour. Depends on T059

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies
- **Foundational (Phase 2)**: depends on Setup; blocks all user stories
- **US1 (Phase 3)**: depends on Foundational
- **US2 (Phase 4)**: depends on Foundational; its UI tasks (T031–T035) build on the US1 window, buttons and Inventory (T018–T022). T027 and T029 (classifier test + implementation) depend only on Foundational
- **US3 (Phase 5)**: depends on Foundational and on the US1 footer (T021); independent of US2
- **Polish (Phase 6)**: after the desired stories are complete
- **Amendment (Phase 8)**: T051 → T052 → T054 (pinned order, layout tests and code); T053 is the
  user's in-game API gate and blocks T055; T055 → T056, T057, T058 (T057 and T058 in parallel with
  T056) → T059 → T060. T051/T052 are independent of the keyring tasks, so the pinned Hearthstone can
  ship first

### Within Each Story

- Unit tests are written first and must fail before the matching Logic implementation
- Logic (pure) → Inventory → UI → Core wiring → lint/test/in-game check

### Parallel Opportunities

- Setup: T003, T004, T005, T006 together after T001
- Foundational: T007, T008, T009, T010 together; then T011, T012, T013 together (different files); T014 after T012 and T013 (it prints the Compat diagnostics); T015a needs only the game client, so it can run at any time before Phase 3
- US1: T016 and T020 in parallel with each other; T017 → T018 → T019 and T021 → T022 → T023 → T024 are two chains; T021 needs T018 (`FreeAndTotal`), and T022 also needs T017 (Layout) and T020 (buttons)
- US2: T027, T028 in parallel; T029, T032, T035 in parallel
- US3 can proceed in parallel with US2 once T021 is done (different files apart from `Core.lua`/`Frame.lua` touch points — sequence those)

---

## Parallel Example: User Story 2

```text
Task: "T027 Write tests/unit/classifier_spec.lua"
Task: "T028 Extend tests/unit/layout_spec.lua for Group()"

Task: "T029 Implement Logic/Classifier.lua"
Task: "T032 Implement UI/Sections.lua"
Task: "T035 Implement UI/Legend.lua"
```

## Parallel Example: User Story 1

```text
Task: "T016 Write tests/unit/layout_spec.lua (columns/compute)"
Task: "T020 Implement UI/ItemButtons.lua button pool"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1 Setup → Phase 2 Foundational
2. Phase 3 US1
3. **Stop and validate**: the US1 rows of quickstart.md §4 in game (§3 was done in T015a)
4. Usable as a plain combined bag replacement

### Incremental Delivery

1. Setup + Foundational → addon loads, `/bagger debug` works
2. + US1 → combined bag (MVP)
3. + US2 → categories, colours, legend
4. + US3 → money display
5. Polish → interface value, docs, changelog, full checklist

---

## Notes

- [P] tasks touch different files with no dependency on incomplete tasks
- Never call `SetPoint`/`Show`/`Hide` on item buttons during `InCombatLockdown()` (constitution Principle II)
- No code path may move, sell, use or delete items (FR-006, Principle III)
- Commit after each task or logical group
