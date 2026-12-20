# Feature Specification: Combined Bag with Item Categories

**Feature Branch**: `001-combined-bag-categories`

**Created**: 2026-12-17

**Status**: Draft

**Input**: User description: "Add-on should display all bags in a big one and classify items by types: quest food, quest items, equipment, food and usable items such as flasks and potions, miscellaneous items, junk, crafting materials. Each item should be marked by color based on type. Add-on should show gold"

## Clarifications

### Session 2026-12-17

- Q: Which category should arrows and bullets go into? → A: Equipment (the earlier default is confirmed).
- Q: Which category should profession recipes (patterns, plans, formulas, skill books) go into? → A: Crafting materials (the earlier default is confirmed).
- Q: How should the empty slots of specialty bags (quiver, ammo pouch, soul shard, herb or enchanting bag) be shown? → A: In the same "Empty" area, placed after the general-purpose empty slots and visibly marked; the free-slot count covers general-purpose slots only.
- Q: When the game opens bags by itself (at a vendor, bank, mailbox, auction house or trade), should the combined window open by itself too, and close again when you leave? → A: Yes — it opens wherever the default bags would open by themselves and closes when the game would close them.
- Q: Are the remaining default placements right: spell reagents (class 5 Reagent) under Consumables, and spare bags, quivers and keys under Miscellaneous? → A: Spell reagents move to Miscellaneous; spare bags, quivers and keys stay in Miscellaneous.

### Session 2026-12-17 (amendment: flat layout)

- Q: Should the window show the category names (and "Empty") as headers above each group? → A: No. The names are removed from the window; the corner-bracket colour (and the legend) identify the category.
- Q: How should the groups be arranged? → A: By default the groups are concatenated into one continuous grid, in category order, empty slots last, with no row break or gap between groups. A title-bar button switches "separate groups" on: each group then starts on a new row, with a small gap above it.
- Q: Is the separate-groups choice remembered? → A: Yes, per character, like the window position. Default is off.

### Session 2026-12-17 (amendment: pinned Hearthstone, flat by default, keyring)

- Q: Where should the Hearthstone go, given that it is Miscellaneous by classification? → A: Always first in the window, whatever its category, in both layouts (FR-018). It keeps its Miscellaneous bracket colour. The rule is a small list of pinned item IDs, so more items can be pinned later.
- Q: How should items be shown by default? → A: Items are grouped by category in the fixed order and the groups are concatenated into one continuous grid (no row break, gap or names between groups, empty slots last; inside a group, bag order), already the default since FR-017; the title-bar button separates the groups, the choice is saved per character, and the colour brackets mark the category in both layouts.
- Q: Should the keyring be shown in the combined window? → A: Yes (this reverses the earlier "keyring out of scope" assumption). Its slots appear after the carried bags as specialty slots: empty keyring slots are dimmed and never counted in the free-slot footer (FR-019). The default keyring window must not stay open next to Bagger (FR-020). On this client the keyring is bag `-1` (default window `ContainerFrame2`, "Связка ключей"), checked through `ns.Compat` only (FR-021, research R14).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One combined bag window (Priority: P1)

The player opens their bags (bag key, "open all bags" key, or clicking any bag slot) and, instead of
up to five separate bag frames, sees a single window holding every item from the backpack, all
equipped bags and the keyring. Items can be used, moved, split, dragged and linked exactly as in the default bags,
including during combat.

**Why this priority**: This is the core of the add-on. Without it nothing else has anywhere to be
shown, and on its own it already removes the hunting across separate bag frames.

**Independent Test**: With several bags equipped and items in each, open bags and confirm every
item appears once in a single window, and that using/moving items works in and out of combat.

**Acceptance Scenarios**:

1. **Given** the player has a backpack and four equipped bags containing items, **When** they press
   the bag key, **Then** one window opens showing every item from all five containers and no default
   bag frame opens.
2. **Given** the combined window is open, **When** the player right-clicks a usable item while in
   combat, **Then** the item is used just as it would be from the default bag.
3. **Given** the combined window is open, **When** an item is looted, moved, sold or consumed,
   **Then** the window reflects the change without the player reopening it.
4. **Given** the combined window is open, **When** the player presses the bag key again or Escape,
   **Then** the window closes.
5. **Given** the player swaps an equipped bag for one of a different size, **When** the window is
   next shown, **Then** the number of slots matches the new total capacity.
6. **Given** the combined window is closed, **When** the player opens a vendor (or any other
   window at which the default bags open by themselves), **Then** the combined window opens and no
   default bag frame opens; **When** the player then leaves the vendor, **Then** the combined
   window closes if the default bags would have closed.
7. **Given** the character carries keys in the keyring, **When** the player opens bags (or presses
   the keyring key or button), **Then** the keys appear in the combined window after the items of
   the carried bags, the empty keyring slots are dimmed and not counted in the free-slot footer,
   a key can be used with a right-click like any item, and no default keyring window opens next
   to Bagger.

---

### User Story 2 - Item categories with colour marking (Priority: P2)

Each item in the combined window is classified into exactly one category, placed in that category's
group of the window (groups follow one another in category order; pinned items such as the
Hearthstone come before all groups, FR-018), and visibly marked with the category's colour, so the player can tell at a glance what is quest-related, what is gear, what
is consumable, what is crafting material and what is junk.

Categories:

| Category | What belongs here (game item class → subclasses, as reported by the WoW Forever client) |
|----------|-------------------|
| Quest items | Class 12 Quest; plus any item the game flags as a quest item or quest starter, whatever its class |
| Junk | Any item of Poor (grey) quality, whatever its class |
| Equipment | Class 2 Weapon (all subclasses, incl. Warglaives, Exotic, Spears, Fishing Pole); Class 4 Armor (all subclasses, incl. Miscellaneous jewellery/trinkets, Cosmetic, Shields, Librams, Idols, Totems); Class 6 Projectile (Arrows, Bullets) |
| Consumables | Class 0 Consumable (Explosives, Potions, Elixirs, Flasks, Scrolls, Food & Drink, Permanent and Temporary enhancements, Bandages, Remedies, Devices, Other) |
| Crafting materials | Class 7 Trade Goods (Parts, Cloth, Leather, Metal & Stone, Cooking, Herb, Elemental, Enchanting, Other); Class 9 Recipe (all professions and Books) |
| Miscellaneous | Class 1 Container (all bag types); Class 5 Reagent (spell reagents); Class 11 Quiver (Quiver, Ammo Pouch); Class 13 Key (Key, Lockpick); Class 15 Miscellaneous (Junk subclass when not grey, Reagent, Pet, Holiday, Other, Mount); obsolete classes (3, 8, 10, 14); any class or subclass not listed here |

**Why this priority**: The classification and colouring is the add-on's distinguishing value, but it
depends on the combined window from Story 1 to be shown.

**Independent Test**: Place at least one item of every category in the bags, open the window, and
confirm each sits in the expected category group (in the right place in the category order), is marked with that category's colour, and that
no item is unmarked.

**Acceptance Scenarios**:

1. **Given** the bags contain a health potion, a quest item, a sword, linen cloth and a grey item,
   **When** the window opens, **Then** they are marked with the Consumables, Quest items, Equipment,
   Crafting materials and Junk colours respectively.
2. **Given** an item matches more than one category (e.g. a grey-quality sword), **When** it is
   classified, **Then** it is placed in a single category following the fixed precedence order
   (FR-010).
3. **Given** an item cannot be classified (e.g. its information is not yet available from the game),
   **When** the window is shown, **Then** the item appears as Miscellaneous and is reclassified once
   its information becomes available.
4. **Given** the window is open, **When** the player hovers over an item, **Then** the item tooltip is
   shown as usual and the colour marking does not obscure the item icon, stack count or cooldown.
5. **Given** the categories are being learned by a new player, **When** they open the window,
   **Then** a legend naming each category with its colour is available in the window.
6. **Given** the bags contain items of several categories, **When** the window opens, **Then** items
   are shown as one continuous grid with no category names, grouped by category in the fixed order:
   Quest items, Equipment, Consumables, Crafting materials, Miscellaneous, Junk; the last item of a
   group is directly followed by the first item of the next (no row break, no gap), then the empty slots.
7. **Given** a category has no items, **When** the window is shown, **Then** it takes no room.
8. **Given** an item of a new category is looted, **When** the window updates, **Then** the item
   appears in its category's group (creating the group if it had no items).
9. **Given** the window is open, **When** the player clicks the "separate groups" button in the
   title bar, **Then** every group starts on a new row with a small gap above it (no names are
   shown); clicking it again returns to the continuous grid. The state is remembered per character
   across `/reload` and relogin; a character that never used the button sees the continuous grid.
10. **Given** the player carries a Hearthstone (a Miscellaneous item), **When** the window opens in
    either layout, **Then** the Hearthstone is the very first item (flat: the first slot; separated
    groups: alone at the start of the first row, before the first category group) and still carries
    the Miscellaneous bracket colour. **Given** the player carries several Hearthstones, **Then**
    all of them come first, in bag order.

---

### User Story 3 - Gold display (Priority: P3)

The combined window shows the character's current money in gold, silver and copper, updating
whenever money changes.

**Why this priority**: Useful and expected in a bag window, but small and independent of item
handling.

**Independent Test**: Open the window, note the displayed money, buy or sell something at a vendor,
and confirm the displayed amount changes to match the default UI.

**Acceptance Scenarios**:

1. **Given** the character has 12g 34s 56c, **When** the window opens, **Then** it shows 12 gold,
   34 silver and 56 copper with the usual coin icons.
2. **Given** the window is open, **When** the player loots or spends money, **Then** the displayed
   amount updates immediately.
3. **Given** the character has 0 copper, **When** the window opens, **Then** it shows zero rather
   than an empty field.

---

### Edge Cases

- Bags opened at login or `/reload` before item information is loaded: items show as Miscellaneous
  until information arrives, then recolour without the player reopening the window.
- Empty slots: shown together after the last category group (not
  category-coloured, and without a name), so the player can still drag items into a free slot. Empty slots of
  general-purpose bags come first; empty slots of specialty bags follow and carry a visible mark
  showing they accept only certain items.
- Inventory completely full: all slots visible with no overflow off-screen; free-slot count shows 0.
- General-purpose bags full while a specialty bag still has room: free-slot count shows 0 and the
  remaining empty slots are all marked as specialty slots.
- Specialty bags (quiver, ammo pouch, soul shard bag, herb/enchanting bags): their slots are
  included in the combined window; their contents are classified like any other item. Their
  empty slots are marked and excluded from the free-slot count (FR-005, FR-014).
- Entering combat while the window is open, or opening it during combat: the window stays usable
  and items remain clickable. If bag contents change during combat and the game forbids
  rearranging item buttons, groups are re-laid out as soon as combat ends; until then every
  item still shows its correct icon, count and colour. Known limit: on a client that forbids
  showing new item buttons in combat, the slots added by a bag equipped or swapped for a bigger
  one during combat appear only when combat ends (research R6).
- Many categories with few items each: the layout stays compact so a full inventory still fits on
  screen without scrolling at the default scale.
- Keyring: its slots come after the carried bags and are treated as specialty slots (dimmed when
  empty, left out of the free-slot count, FR-019); keys are classified like any item (class 13
  Key is Miscellaneous). A character whose keyring does not exist or reports no slots shows
  nothing extra. The keyring's bag ID is looked up through `ns.Compat`, never hard-coded
  (FR-021).
- Pinned item inside a specialty bag or the keyring: it still comes first; only its slot's own
  dimming (empty slots only) is unaffected.
- Bank, vendor, mail and trade windows open: item interactions (sell on right-click, attach to mail,
  drag to bank, place in trade) behave as with the default bags.
- Items being moved or locked (e.g. mid-drag or pending server confirmation) are shown as locked and
  are not reclassified mid-action.
- Character holds more money than fits the display width (e.g. six-figure gold): the full value
  remains readable.

## Requirements *(mandatory)*

### Functional Requirements

**Combined window**

- **FR-001**: The add-on MUST show the contents of the backpack, every equipped bag and the
  keyring (FR-019) in a single window, each occupied slot appearing exactly once.
- **FR-002**: Opening bags by any standard means (bag key, open-all-bags key, clicking the backpack
  or a bag slot) MUST open the combined window instead of the default bag frames; closing by the
  same key or Escape MUST close it.
- **FR-002a**: Wherever the game opens the default bags by itself (vendor, bank, mailbox, auction
  house, trade), the combined window MUST open instead; wherever the game then closes the default
  bags by itself (e.g. on leaving the vendor), the combined window MUST close.
- **FR-003**: Every interaction available on an item in the default bags (use, equip, split stack,
  drag/drop, shift-click link, sell to vendor, place in mail/trade/bank) MUST work identically from
  the combined window, including using items while in combat.
- **FR-004**: The window MUST update automatically when bag contents, bag sizes or item lock state
  change, without the player reopening it.
- **FR-005**: The window MUST show the number of free slots remaining, counting only slots of
  general-purpose bags (the backpack and bags that accept any item); empty slots of specialty
  bags and of the keyring MUST NOT be counted.
- **FR-006**: The add-on MUST NOT move, sell, delete, equip or otherwise act on any item except in
  direct response to the player's own click.
  > **Superseded for the sort button only by feature 003**
  > (`specs/003-sort-bags-button/spec.md`): after the player's click on the sort button the add-on
  > moves items between slots of the carried bags until the sort ends or stops. It still never
  > sells, deletes, uses, equips, mails or trades an item, and nothing else moves one.
- **FR-007**: The player MUST be able to move the window; its position MUST be remembered across
  sessions per character.

**Classification and colours**

- **FR-008**: Every non-empty slot MUST be assigned to exactly one of: Quest items, Equipment, Consumables, Crafting materials, Junk, Miscellaneous.
- **FR-009**: Each category MUST have its own distinct colour, and each item MUST be visibly marked
  with its category colour in a way that leaves the icon, stack count, cooldown and lock state
  readable.
- **FR-010**: When an item qualifies for more than one category, the category MUST be chosen by a
  fixed precedence: Quest items → Junk → Equipment → Consumables → Crafting materials →
  Miscellaneous.
- **FR-011**: Items whose information is not yet available MUST be treated as Miscellaneous and
  reclassified as soon as the information becomes available.
- **FR-012**: The window MUST offer a legend showing each category name next to its colour.
- **FR-012a**: Classification MUST depend only on the game's item class/subclass identifiers, item
  quality and quest flags — never on item-type names — so it gives identical results on every client
  language (e.g. Russian and English clients).
- **FR-012b**: An item class or subclass not listed in the category table MUST fall to
  Miscellaneous rather than produce an error or an unmarked item.
- **FR-013**: Category colours MUST remain distinguishable from the game's item-quality colours
  where both are shown, so a category mark is not mistaken for item rarity.
- **FR-014**: Items MUST be shown in groups, one per category, in the order Quest items,
  Equipment, Consumables, Crafting materials, Miscellaneous, Junk; categories with no items MUST
  take no room; empty bag slots MUST come last, general-purpose slots first, followed by
  specialty-bag slots (quiver, ammo pouch, soul shard bag, profession bags), which MUST be
  visibly marked as accepting only certain items (the keyring's empty slots are specialty slots,
  FR-019). Pinned items (FR-018) come before the first group. The window MUST NOT show category
  names or an "Empty" label as headers.
- **FR-017**: By default (separate groups off) the groups MUST be concatenated: items MUST flow in
  one continuous grid in that order, wrapping at the column count, with no row break or gap
  between groups and the empty slots directly after the last item. The title bar MUST offer a
  button (next to the legend button) that toggles "separate groups": when on, each non-empty group
  (the empty slots included) MUST start on a new row, with a small gap above it. The choice MUST be
  remembered per character across sessions (default off), and the button's tooltip MUST say what
  it does and its current state, in the client language. Toggling is a layout change only: it MUST
  work in combat as far as the game allows (deferred to `PLAYER_REGEN_ENABLED` otherwise) and
  MUST NOT act on any item.
- **FR-014a**: When contents change, items MUST move to their correct group automatically; if the
  game forbids rearranging during combat, the re-layout MUST happen as soon as combat ends, and no
  item may become unusable or hidden in the meantime. The one exception is slots added by a bag
  equipped or enlarged during combat, on a client that forbids showing new item buttons in
  combat: those appear when combat ends (see Edge Cases).

**Pinned items, flat default and keyring (amendment 2026-12-17)**

- **FR-018**: Items whose numeric item ID is in the pinned list MUST be shown first in the window,
  before every category group, whatever their category. The list is one ordered table of item IDs
  in one place, initially the Hearthstone (item ID 6948), so more can be added later without
  changing the ordering code. The match MUST use the numeric item ID, never an item name (FR-012a;
  the client is ruRU). Several copies or stacks of pinned items all go first: in pinned-list order,
  then in bag order. In the flat layout (FR-017) a pinned item is simply the first slot(s) of the
  grid, followed by the first category group without a break; with separate groups on, the pinned items form a leading group that starts the first row,
  before the first category group (no label, no gap above it). A pinned item keeps its
  classification and bracket colour (the Hearthstone stays Miscellaneous), is removed from its category group (never shown twice), is never moved out of
  its slot in the bags, and the rule uses no WoW API (pure ordering).
- **FR-019**: When the client has a keyring, its slots MUST appear in the combined window, after the
  slots of the carried bags in bag order. Keyring slots are specialty slots: an empty keyring slot
  is dimmed like an empty specialty-bag slot, placed after the general-purpose empty slots and
  never counted in the free-slot total (FR-005, FR-014), whatever the bag-family API returns for the
  keyring (it returns 0 on this client). The number of keyring slots is its real size:
  `GetKeyRingSize()` when it exists (8 on this client, may grow as keys are added), bounded by the API
  slot count of the keyring bag (32, its maximum), and the API count only when `GetKeyRingSize` is
  missing (research R14). An occupied keyring slot (keys) is
  classified like any item (class 13 Key is Miscellaneous), and every item interaction of FR-003,
  including use by right-click, works from it.
  > **Superseded in part by feature 002** (`specs/002-keyring-separate-section/spec.md`): the
  > keyring's placement (after the bag slots, inside the Miscellaneous group or the Empty area) and
  > the Miscellaneous classification of its keys no longer apply; the keyring is now its own
  > separate block. The rest of FR-019 (real size, empty slots never counted, item interaction) stands.
- **FR-020**: The default keyring window MUST NOT stay open next to Bagger: wherever the game opens it,
  Bagger hides it as it does the default bag frames (the default keyring window is hidden whenever it
  is shown, since the function the game uses to open it is not known; `ToggleKeyRing` does not exist on
  this client). Opening or toggling a bag by the keyring's bag ID MUST show or toggle the combined
  window, like any bag-open trigger (FR-002).
- **FR-021**: The keyring's bag ID and slot count MUST come from `ns.Compat` only
  (feature-checked: `KEYRING_CONTAINER`, which is `-1` on this client; research R14), through
  a function that returns the ID or nil; the slot count is `min(GetKeyRingSize(), API count)`. When the keyring is unavailable or reports no slots,
  Bagger MUST behave as before this amendment (no keyring slots, nothing hidden, no error).

**Money**

- **FR-015**: The window MUST display the current character's money in gold, silver and copper.
- **FR-016**: The displayed money MUST update whenever the character's money changes.

### Key Entities

- **Bag slot**: A position in the backpack, an equipped bag or the keyring; empty or holding one item stack.
  Attributes: container, slot index, item (if any), locked state, whether the container is
  general-purpose or specialty (the keyring is always specialty).
- **Item category**: One of the six named categories. Attributes: name, colour, precedence rank,
  display order.
- **Category group**: The run of items of one category (plus the final run of empty slots); it
  has no label, and takes no room when empty. The pinned items (FR-018) form a leading group of
  their own, which is part of the continuous grid in the flat layout.
- **Pinned item**: An item whose numeric ID is in the pinned list (initially the Hearthstone,
  6948); shown first, whatever its category.
- **Item classification**: The category assigned to the item currently in a slot; re-derived when
  the slot's contents change or item information arrives.
- **Window settings** (per character): window position and the separate-groups choice; saved
  between sessions.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With a full inventory (all bag slots occupied), 100% of items appear in the combined
  window and each appears exactly once.
- **SC-002**: The combined window opens with no noticeable delay or frame hitch on a full inventory
  — perceived as instant (well under a quarter of a second).
- **SC-003**: In a test set containing at least 3 known items of each category, at least 95% of items
  are marked with the expected category colour, and 100% are marked with some category.
- **SC-004**: A player can identify all quest-related items in a full inventory within 5 seconds of
  opening the window.
- **SC-005**: Zero "action blocked by an add-on" or script errors occur across the in-game test
  checklist (login, reload, opening bags in and out of combat, full inventory, vendor/bank/mail use).
- **SC-006**: The displayed money matches the default UI's money display 100% of the time after any
  money change.
- **SC-007**: Using an item from the combined window during combat succeeds in 100% of attempts
  where the same use would succeed from the default bags.

## Assumptions

- Scope is the character's carried inventory (backpack, equipped bags and, since the 2026-12-17
  amendment, the keyring). The bank and other characters' inventories are out of scope for this
  feature.
- "Junk" means poor-quality (grey) items as defined by the game.
- "Food and usable items such as flasks and potions" are grouped as one category named Consumables.
- "Quest food" in the original request is folded into Quest items (confirmed with the user).
- Within a group, items keep their relative bag order (no sorting within groups in this feature).
  Bag order is the backpack, the equipped bags in slot order, then the keyring.
- By default the category groups follow one another in one continuous grid (the flat layout, FR-017;
  inside a group, bag order); separating the groups is an opt-in per character (FR-017). This default is already implemented.
- The Hearthstone is pinned first by item ID 6948 (confirmed with the user); further pinned items
  are out of scope for this feature (the list is built to take them later).
- Keys sit in the keyring; the keyring's bag ID on this client is `-1` and its default window is
  `ContainerFrame2` (user diagnostics, 2026-12-17); `KEYRING_CONTAINER` is `-1` too, the visible
  keyring has 8 slots (`GetKeyRingSize()`) while the API reports 32, and `ToggleKeyRing` does not exist
  (verified in game, research R14).
- Gold display shows the current character only; account-wide totals across characters are out of
  scope.
- Default category colours are chosen by the add-on; letting players customise colours or turn
  categories off is out of scope for this feature.
- Sorting, stacking and search are out of scope for this feature (candidates for later features).
- The add-on works with no other add-ons installed (constitution Principle V) and must be safe to use
  in combat (Principle II).
- The class/subclass list in User Story 2 was captured from the live WoW Forever client
  (ruRU locale) on 2026-12-17. It differs from original vanilla: Consumable gained Remedies,
  Devices, Permanent/Temporary enhancements; Container gained Mining, Leatherworking, Tackle Box,
  Cooking, Reagent and Accessory bags; Weapon gained Warglaives, Exotic and Spears; Armor gained
  Cosmetic; Trade Goods uses the modern subclasses (Cloth, Leather, Metal & Stone, …).
- Arrows/Bullets count as Equipment because they occupy the ammo slot (confirmed with the user).
- Recipes count as Crafting materials, so everything profession-related is in one group
  (confirmed with the user).
- Spell Reagents (class 5) count as Miscellaneous, keeping Consumables for items the player
  uses directly; spare bags, quivers and keys count as Miscellaneous (confirmed with the user).
- Classification relies only on information the WoW Forever client exposes about an item (quality,
  class/subclass IDs, quest flags); items the client describes ambiguously fall to
  Miscellaneous.
