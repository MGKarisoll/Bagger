# Feature Specification: Sort Bags Button

**Feature Branch**: `003-sort-bags-button`

**Created**: 2026-12-19

**Status**: Draft

**Input**: User description: "add order button using default order button icon"

**Clarification (2026-12-19)**: The button runs Bagger's own sort, which physically rearranges
items in the bags. It does not use the game's built-in bag sort and is not a view-only reordering.

## Clarifications

### Session 2026-12-19

- Q: If sorting a full, badly shuffled inventory one move at a time is slower than the 15-second target, which matters more: the speed target or moving strictly one item at a time? → A: Speed wins: if the in-game measurement misses 15 seconds, several independent moves at once are allowed, recorded as a deviation from the constitution.
- Q: Should the sort also move matching items into specialty bags, or leave specialty bags alone? → A: Move matching items from normal bags into specialty bags when there is room, and also sort the contents inside each specialty bag.
- Q: While a sort is running, what should a second click on the sort button do? → A: Cancel: the click stops the sort cleanly, and the tooltip says so while it is running.
- Q: Between sorts, should the window show a group's items from general-purpose bags before its items from specialty bags, even though that changes today's order for anyone with a specialty bag in a middle bag slot? → A: Yes, general-purpose first, always.
- Q: If the game refuses to put an item into a specialty bag that should accept it, what should the sort do? → A: Skip that item for this sort and sort the rest.
- Q: Using an item that is not consumed (the Hearthstone, a reusable trinket) during a sort cannot be detected; should that be accepted? → A: Yes: the sort stops only for actions that lock or change a bag slot.
- Q: When combat starts during a sort, should the message differ from the one shown when the button is clicked in combat? → A: Yes, a separate message.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Sort the bags with one click (Priority: P1)

The player's bags have become messy. They open the Bagger window and click the sort button, which
carries the same icon as the game's default bag clean-up button. Bagger moves the items in the bags
into a tidy order: the Hearthstone first, then items by category in the order the window already
uses, similar items next to each other, and all free slots at the end.

**Why this priority**: This is the whole point of the request.

**Independent Test**: Scatter items of several categories across the bags, click the button, and
check that the bags end up in the defined order with every item still present in the same
quantity.

**Acceptance Scenarios**:

1. **Given** the window is open outside combat and items are scattered across the general-purpose
   bags, **When** the player clicks the sort button, **Then** the items are moved so that bag order
   is: pinned items, then each category in the window's category order, then empty slots.
2. **Given** bags that are already sorted, **When** the player clicks the button, **Then** nothing
   moves.
3. **Given** the player hovers the button, **When** the tooltip appears, **Then** it says what the
   button does, in the client language.
4. **Given** a sort is running, **When** the player clicks the button again, **Then** the sort
   stops cleanly and no second sort starts; the next click after that starts a new sort.
5. **Given** a sort is running, **When** the player hovers the button, **Then** the tooltip says
   that a click stops the sort.

---

### User Story 2 - Combine partial stacks (Priority: P2)

The player has several partial stacks of the same item. Sorting merges them into as few stacks as
possible, which frees slots.

**Why this priority**: Expected of a bag sort and matches the default button, but the sort is
useful without it.

**Independent Test**: Split a stackable item into several partial stacks, click the button, and
check that at most one partial stack of that item remains in the general-purpose bags (and at
most one in each specialty bag that holds the item) and the total count is unchanged.

**Acceptance Scenarios**:

1. **Given** two or more partial stacks of the same item in general-purpose bags, **When** the sort
   finishes, **Then** they are merged into full stacks plus at most one partial stack.
2. **Given** partial stacks of the same item in two different specialty bags, **When** the sort
   finishes, **Then** each of those bags may keep one partial stack, because items never move out
   of a specialty bag.

---

### User Story 3 - A sort never leaves the bags in trouble (Priority: P1)

Something interrupts the sort: combat starts, an item is still locked, or the player picks an item
up. The sort stops cleanly. Every item is still in a bag (or on the cursor only if the player put
it there), and the player can click again later to finish the job.

**Why this priority**: Losing or misplacing items is worse than not sorting at all.

**Independent Test**: Start a sort on a full inventory and enter combat while it is running;
compare the item counts before and after.

**Acceptance Scenarios**:

1. **Given** the player is in combat, **When** they click the button, **Then** nothing moves and a
   message says sorting is not possible in combat.
2. **Given** a sort is running, **When** combat starts, **Then** the sort stops, a message says it
   was stopped because combat started (a different text from scenario 1), and it does not resume
   on its own.
3. **Given** a sort is running, **When** the player picks up, moves or uses up an item (eats,
   drinks, or otherwise changes what a bag slot holds), **Then** the sort stops without overriding
   the player's action.
4. **Given** a sort is running, **When** the player uses an item that is not consumed (for example
   the Hearthstone), **Then** the sort may carry on, because nothing in the bags changed.

---

### User Story 4 - A predictable order inside each group (Priority: P2)

After a sort, the player can find an item by looking at its group: inside every group the best
items come first, items of the same kind sit together, and copies of the same item are neighbours.
Sorting the same bags always gives the same arrangement, on any client language.

**Why this priority**: The window already groups by category without sorting; the order inside a
group is what the sort adds for the eye. The sort is still useful (stacks merged, bags compacted)
if this order were simpler.

**Independent Test**: Put a known set of items of one category in the bags in random order, sort,
and compare the result with the order rules slot by slot; shuffle and sort again and compare the
two results.

**Acceptance Scenarios**:

1. **Given** a rare, an uncommon and a common item in the same group, **When** the sort finishes,
   **Then** they appear in that order: rare, uncommon, common.
2. **Given** items of the same quality but different kinds in one group (for example two weapons
   and two pieces of armour), **When** the sort finishes, **Then** items of the same kind are next
   to each other and the kinds do not interleave.
3. **Given** several stacks of the same item that cannot be merged further, **When** the sort
   finishes, **Then** they are next to each other, the fullest first.
4. **Given** the same set of items in two different starting arrangements, **When** each is sorted,
   **Then** both end in the same arrangement, except that identical stacks may have traded places.
5. **Given** the same items on a ruRU and an enUS client, **When** each is sorted, **Then** the
   arrangement is the same.
6. **Given** bags that were just sorted, **When** the player looks at the window in either layout,
   **Then** the items of each group appear in this order within each part of the group: the part
   in the general-purpose bags, and the part in each specialty bag.

---

### Edge Cases

- Two different items tie on every ordering rule except identity (same quality, same kind): the
  item's numeric ID decides, so the order never depends on the starting arrangement.
- Two identical stacks (same item, same count): either may come first; no move is spent on
  exchanging them.
- An item's quality or kind is not known yet: the sort stops (see "details are not yet loaded"
  below) instead of placing it by guesswork.
- A group shows items from both general-purpose and specialty bags: in the window the items from
  general-purpose bags come first, then those in specialty bags, each part in the order above.
- Several pinned items: they follow the pinned list's order, not the rules for groups.
- An item is already on the cursor when the button is clicked: nothing moves, the item stays on the
  cursor, and a message explains why.
- An item stays locked (for example, the server is slow to answer): the sort waits up to 3
  seconds, then stops with a message instead of retrying forever.
- Bag contents change during the sort (loot, quest reward, an item used up): the sort stops with
  a message; it never overwrites or loses the new item, and the next click sorts it in.
- The inventory is completely full: the sort still reaches the defined order by exchanging items.
- The Bagger window is closed during a sort: the sort stops.
- A vendor, bank, mail or trade window opens or closes during a sort: the sort stops. A sort never
  sells, deposits, mails or trades anything.
- A specialty bag (quiver, ammo pouch, soul bag, profession bag, reagent-type bag) is full: the
  matching items that do not fit stay in the general-purpose bags, sorted with the rest.
- An item fits more than one specialty bag: it goes to the first such bag, in bag order, that has
  room.
- An item is in a specialty bag: it never moves out to a general-purpose bag.
- The game refuses to put an item into a specialty bag that should accept it: the item goes back
  to where it was, is left in the general-purpose bags for the rest of this sort, and everything
  else is still sorted. No message is shown for it.
- The keyring: its contents do not move.
- An item's details are not yet loaded: the sort does not guess; it stops with a message and can be
  retried.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The window's title bar MUST offer a sort button next to the existing legend and
  "separate groups" buttons.
- **FR-002**: The button MUST show the icon of the game's default bag clean-up button. If that art
  is not available in the client, the button MUST still be visible, recognisable and clickable.
- **FR-003**: The button's tooltip MUST describe the action, in the client language (ruRU and
  enUS).
- **FR-004**: A sort MUST start only from the player's click. Opening the window, looting or any
  other event MUST NOT start or resume one.
- **FR-005**: A sort MUST rearrange items within the carried bags only (backpack included). The
  keyring, the bank and equipped gear MUST NOT be touched.
- **FR-005a**: Items in general-purpose bags that a carried specialty bag accepts (quiver, ammo
  pouch, soul bag, profession bag, reagent-type bag) MUST be moved into that bag while it has room.
  An item MUST NOT be put into a bag that does not accept it, and MUST NOT be moved out of a
  specialty bag. If the game refuses such a move, the item MUST be returned to its slot at once,
  MUST NOT be tried again in the same sort, and the sort MUST carry on with everything else.
- **FR-005b**: The contents of each specialty bag MUST be sorted inside that bag, by the same order
  as FR-006 and FR-007, with its empty slots last, and its partial stacks merged (FR-008).
- **FR-006**: The resulting order of the general-purpose bags MUST be: pinned items (the Hearthstone), then categories in
  the window's existing order (Quest, Equipment, Consumables, Crafting, Miscellaneous, Junk), then
  empty slots.
- **FR-007**: Inside each group (each category, and the same within every specialty bag) items
  MUST be ordered by the following rules, each applied only when the earlier ones tie:
  1. **Quality**, highest first (legendary, epic, rare, uncommon, common, poor).
  2. **Item type**, by the game's numeric item type (weapon, armour, consumable, trade goods ...),
     lowest number first.
  3. **Item subtype**, by the game's numeric subtype within that type (for example sword, mace,
     cloth, leather), lowest number first.
  4. **Item**, by its numeric item ID, lowest first, so that all stacks of one item are adjacent.
  5. **Stack size**, largest first.
- **FR-007a**: The order MUST NOT use item names or any other localized text, so ruRU and enUS
  clients give the same result.
- **FR-007b**: The order MUST be fully determined by the set of items: sorting the same items from
  any starting arrangement MUST give the same arrangement, identical stacks being interchangeable.
- **FR-007c**: Pinned items are not subject to FR-007: they come first, in the pinned list's order
  (several copies of one pinned item: largest stack first).
- **FR-007d**: The order inside groups applies to the result of a sort only. Between sorts the
  window keeps showing items in the order they lie in the bags; a newly looted item is not moved
  into place until the next sort. One thing changes compared with before this feature, at all
  times: inside a group, the items lying in general-purpose bags are shown before the items lying
  in specialty bags (each part in bag order). Without a specialty bag, or with it in the last bag
  slot, the window looks as it did before.
- **FR-007e**: There MUST be one fixed order for all groups; the player cannot choose or change the
  ordering rules in this feature.
- **FR-008**: The sort MUST merge partial stacks of the same item.
- **FR-009**: The sort MUST NOT delete, sell, use, equip, mail or trade any item.
- **FR-010**: The sort MUST wait while an involved slot is locked and MUST move one item at a
  time by default. If the in-game measurement of a full inventory misses SC-003, the sort MAY
  issue several moves together, at most 8, provided no two of them touch the same slot and every
  other requirement here (FR-009, FR-011, SC-002) still holds. The ability to do so may be built
  from the start, but it MUST stay switched off (one move at a time) until the measurement has
  missed SC-003 and the change is confirmed, with the measured numbers, as a justified deviation
  from the constitution's "one step at a time" rule. If SC-003 is still missed with 8 moves
  together, the target goes back to the player for a decision.
- **FR-011**: The sort MUST NOT start in combat and MUST stop when combat starts. It MUST also stop
  when the player picks up or moves an item, when the contents of a bag slot change for any reason
  other than the sort itself (an item used up, loot, a quest reward), when the Bagger window
  closes, or when a vendor, bank, mail or trade window opens or closes. Using an item that is not
  consumed changes nothing in the bags and need not stop the sort.
- **FR-012**: A sort that cannot finish MUST end with a short message saying why, in the client
  language, and MUST NOT retry by itself. A click on the button in combat and combat starting
  during a sort MUST have different messages.
- **FR-013**: While a sort is running, the button MUST look busy, its tooltip MUST say that a
  click stops the sort, and a click MUST stop the sort cleanly (as in FR-011) without starting a
  new one. A sort the player stopped this way needs no further explanation message.
- **FR-014**: The window MUST keep showing the actual bag contents during and after a sort, in both
  the continuous and the "separate groups" layout.

### Key Entities

- **Sort order**: The defined target arrangement of items over the slots of the general-purpose
  bags, and separately over the slots of each specialty bag.
- **Group**: The items of one category (as the window already shows them). Inside a group the
  order is defined by FR-007. A group can have several parts: the items lying in the
  general-purpose bags, and the items lying in each specialty bag.
- **General-purpose bag**: A carried bag that accepts any item (called "normal bag" in the
  clarification answers above). **Specialty bag**: a carried bag that accepts only certain items.
- **Kind of item**: Its item type and subtype (FR-007 rules 2 and 3).
- **Ordering attributes of an item**: quality, numeric item type, numeric item subtype, numeric item
  ID and stack size. No name, level, price or equipment slot is used.
- **Sort run**: One click's worth of work. It is either idle or running; a running sort ends as
  finished (nothing left to move), cancelled by the player, or stopped with a reason.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: One click sorts the bags; no further input is needed when nothing interrupts.
- **SC-002**: In 100% of completed or interrupted sorts, the total count of every item is the same
  before and after.
- **SC-003**: A full inventory (every general-purpose slot occupied, items of all categories in a
  shuffled order) is sorted within 15 seconds, as the slowest of 3 runs under the player's usual
  connection. If one move at a time misses this target, the target takes priority and several
  moves together are allowed under the conditions of FR-010.
- **SC-004**: A second click right after a completed sort moves 0 items.
- **SC-005**: Sorting causes no Lua errors and no "action blocked" messages, in or out of combat.
- **SC-006**: The game stays responsive while sorting: during the full-inventory measurement of
  SC-003 the player sees no stutter or freeze and can still move the character.
- **SC-007**: After a completed sort, 100% of neighbouring item pairs inside each part of every
  group (the part in the general-purpose bags; the part in each specialty bag) satisfy the order
  rules of FR-007.
- **SC-008**: Sorting the same set of items from 3 different starting arrangements gives the same
  arrangement each time.

## Assumptions

- "Order button" means a button that sorts the bags, like the default bag clean-up button.
- The Hearthstone stays first, as in the window today.
- Inside a group, quality is the leading rule because it is what players look for first; item
  level, required level, vendor price and equipment slot are deliberately not used in this feature.
- Automatic re-ordering of the window between sorts is out of scope.
- The keyring is left alone: the game already puts keys there.
- Which items a specialty bag accepts is what the game itself allows for that bag.
- Sorting the bank, custom sort rules, excluding chosen slots or bags from sorting, a slash command
  for sorting and an undo are out of scope.
- The client lets an addon move several items after a single click, waiting for each move to
  complete. This could not be checked during planning (the game cannot be run there), so it MUST
  be checked in game before any implementation starts: it is the first task, and a failure stops
  the work. If the client allows only one move per click, this spec has to be revisited.
- This feature ends feature 001's "no sorting" scope limit. User-facing documentation that says
  Bagger never moves items by itself must be updated to say it moves them only when the sort button
  is clicked.
