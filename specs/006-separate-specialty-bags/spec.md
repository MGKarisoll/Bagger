# Feature Specification: Specialty Bags as Separate Sections

**Feature Branch**: `006-separate-specialty-bags`

**Created**: 2026-12-22

**Status**: Draft

**Input**: User description: "Every specialty bag (the reagent bag, and soul, herb, quiver and similar bags) gets its own block in the combined window: all of that bag's slots, items first and then its empty slots, on a new row with a small gap above, placed after the ordinary bags' items and empty slots and just above the keyring (last, when the character has no keyring). Items in these blocks leave the category groups but keep their category colours, and the blocks look the same whether 'separate groups' is on or off. Each block is named by a text-only legend entry, as the keyring is. Sorting behaviour does not change."

## Background

A specialty bag is a carried bag that accepts only certain items: the reagent bag, and soul,
herb, enchanting, quiver, ammo pouch and similar bags. Today (features 001 to 003) the combined
window spreads such a bag over the whole window: its items sit inside the category groups, after
the items of the same category that lie in ordinary bags (003 FR-007d), and its empty slots sit
at the end of the empty-slot area, dimmed (001 FR-014). The player cannot see what is in the
reagent bag, or how much room it has left, without hunting through every group.

The keyring already solved the same problem for keys: since feature 002 it is one separate block
at the end of the window, identical in both display modes. This feature gives every specialty
bag the same treatment. The player's own wording was "separate reagents bag and place it above
keyring"; the reagent bag is the case that matters most, and the other specialty bags follow the
same rule, one block per bag.

## Clarifications

### Session 2026-12-22

- Q: What text should the legend entry of a specialty-bag block show? → A: A short name of the bag's kind ("Reagent bag", "Soul bag", "Enchanting bag", "Quiver", ...) from an English/Russian table of kinds, chosen by what the game reports about the bag in numbers, never by a localized name; a kind the table does not know shows a generic "Specialty bag". Two bags of one kind get identical entries. Which bag kinds exist on this client is checked in game.
- Q: In what order should the items inside a specialty-bag block be shown? → A: In the order they lie in the bag (slot order), then the bag's empty slots.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The reagent bag is its own section above the keyring (Priority: P1)

A player who carries a reagent bag opens the combined window. The reagent bag's contents are no
longer mixed into the category groups: all of its slots form one block, its items first and then
its empty slots, starting on a new row with a small gap above it. The block comes after the
items and empty slots of the ordinary bags and just above the keyring; on a character without a
keyring it is the last thing in the window. Items in the block still carry their category
colours.

**Why this priority**: This is what the player asked for. It shows at a glance what the reagent
bag holds and how much room is left in it.

**Independent Test**: Carry a reagent bag with a few items and some empty slots, open the window
with "separate groups" off; the reagent bag's items and empty slots appear together in a block on
its own row, below the ordinary bags' slots and above the keyring, and none of them appear in
the grid above.

**Acceptance Scenarios**:

1. **Given** "separate groups" is off and the character carries a reagent bag holding items,
   **When** the window is shown, **Then** the ordinary bags' items and empty slots form the
   continuous grid as before, and the reagent bag's slots (items first, then its empty slots)
   form a separate block that starts on a new row with a small gap above it.
2. **Given** the character has a keyring, **When** the window is shown, **Then** the reagent
   bag's block is placed directly above the keyring block; **given** the character has no
   keyring, **then** the reagent bag's block is the last block in the window.
3. **Given** an item lies in the reagent bag, **When** the window is shown, **Then** that item
   appears in the reagent bag's block only, not in its category group, and it carries the same
   category colour it had before this feature.
4. **Given** "separate groups" is on, **When** the window is shown, **Then** the reagent bag's
   block looks and is positioned exactly as with "separate groups" off: after the last group and
   the empty slots of the ordinary bags, on its own row, with the same gap.
5. **Given** the player toggles "separate groups" in either direction, **When** the layout
   refreshes, **Then** the block does not move, change or reorder; only the layout of the
   ordinary bags' groups changes.
6. **Given** an item is put into or taken out of the reagent bag, **When** the contents change,
   **Then** the item appears in (or disappears from) the reagent bag's block and never in the
   ordinary bags' grid.

---

### User Story 2 - Every other specialty bag gets its own section too (Priority: P2)

A player who carries a soul bag, herb bag, quiver or similar specialty bag sees one block per
such bag, each built and placed by the same rule as the reagent bag's block. With several
specialty bags the blocks follow one another in bag order, each on its own row with the gap, all
after the ordinary bags' slots and above the keyring.

**Why this priority**: The player chose to extend the reagent-bag rule to all specialty bags.
The reagent bag alone already delivers the main value (Story 1); this makes the rule uniform.

**Independent Test**: Equip a specialty bag other than the reagent bag (for example a quiver or
a soul bag), put matching items in it and open the window; the bag's slots form their own block.
With a second specialty bag equipped there are two blocks, in bag order.

**Acceptance Scenarios**:

1. **Given** the character carries one specialty bag other than the reagent bag, **When** the
   window is shown in either display mode, **Then** all of that bag's slots (items first, then
   its empty slots) form one block on its own row with the gap above, after the ordinary bags'
   slots and above the keyring.
2. **Given** the character carries two or more specialty bags, **When** the window is shown,
   **Then** each bag has its own block, the blocks do not share a row, and they appear in bag
   order.
3. **Given** a specialty bag is equipped, removed or swapped for another bag, **When** the
   contents refresh, **Then** its block appears, disappears or is rebuilt to match, without the
   window being reopened.

---

### User Story 3 - Blocks are named in the legend and the window's numbers stay honest (Priority: P3)

The player can tell which block belongs to which bag: the legend has one text-only entry per
specialty-bag block, as it has for the keyring. The rest of the window's numbers and behaviour
are untouched: the free-slot footer, the dimming of empty specialty slots, item interaction and
the Sort button all behave as before.

**Why this priority**: Separation is useful on its own (Stories 1 and 2); naming the blocks and
keeping the counters and the sort unchanged polishes it and protects existing behaviour.

**Independent Test**: Open the window with a reagent bag and a keyring, open the legend and read
the entries; check the footer; press Sort and compare the result with the behaviour before this
feature.

**Acceptance Scenarios**:

1. **Given** one or more specialty-bag blocks are shown, **When** the player opens the legend,
   **Then** it has one text-only entry (no colour swatch) per block, in the same order as the
   blocks and before the "Keyring" entry; each entry is the short name of the bag's kind (for
   example "Reagent bag" or "Soul bag") in the client language.
2. **Given** a specialty bag whose kind Bagger has no name for, **When** the player opens the
   legend, **Then** that block's entry reads "Specialty bag" in the client language.
3. **Given** empty slots in a specialty bag, **When** the window is shown, **Then** those slots
   keep the specialty dimming and the free-slot footer still does not count them.
4. **Given** an item in a specialty-bag block, **When** the player clicks, right-clicks, drags or
   links it, **Then** it behaves like any item in the window.
5. **Given** any inventory, **When** the player presses Sort, **Then** the moves the sort makes
   and the final content of every bag are the same as before this feature; the window shows each
   specialty bag's sorted contents inside that bag's block.
6. **Given** a character with no specialty bag, **When** the window is shown in either display
   mode, **Then** the window is identical to the one before this feature: no extra row, gap or
   legend entry.

---

### Edge Cases

- A specialty bag with only empty slots: its block still appears, made of the dimmed empty slots.
- A specialty bag that is completely full: its block has items only.
- A block narrower than a full row: it starts at the left edge and is not padded to a full row.
  A block wider than a row wraps at the column count like the rest of the window.
- A pinned item (001 FR-018) that lies in a specialty bag: it still comes first in the window
  and its slot is not shown a second time in the bag's block.
- All ordinary bags are full while a specialty bag has room: the footer shows 0 free and the
  grid above has no empty slots; the specialty bag's empty slots are in its own block.
- Two specialty bags of the same kind (for example two soul bags): two blocks and two legend
  entries, one per bag; the two entries have the same text.
- A specialty bag of a kind Bagger has no name for: its block is shown as any other and its
  legend entry reads "Specialty bag".
- A specialty bag in a middle bag slot, between two ordinary bags: its block is still placed
  after all ordinary bags' slots; ordinary bags are never split by a block.
- The reagent bag and another specialty bag both carried: each has its own block; the blocks
  follow bag order.
- No keyring on the character: the specialty blocks are the last blocks in the window.
- Item information not loaded yet at login: an item in a specialty block shows the provisional
  colour and recolours when the information arrives, as in feature 001; it does not leave the
  block.
- Combat: a layout change that the game forbids during combat is deferred until combat ends, as
  in 001 FR-014a; every item stays visible and usable meanwhile.
- A sort in progress: items the sort moves into a specialty bag appear in that bag's block as
  they arrive.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every carried specialty bag (the reagent bag and any bag that accepts only certain
  items, such as soul, herb, enchanting, quiver and ammo bags) MUST be displayed as one separate
  block containing all of that bag's slots, one block per bag.
- **FR-002**: Inside a block the bag's items MUST come first, in the order they lie in the bag,
  followed by the bag's empty slots. Items in a block MUST NOT be regrouped by category.
- **FR-003**: Each block MUST start on a new row, with the same small gap above it that the
  keyring block has.
- **FR-004**: The specialty-bag blocks MUST be placed after every slot of the ordinary bags (all
  category groups and the ordinary bags' empty slots) and before the keyring block. When the
  character has no keyring, they MUST be the last blocks in the window.
- **FR-005**: With several specialty bags, the blocks MUST appear in bag order.
- **FR-006**: No slot of a specialty bag (item or empty) may appear outside its bag's block, and
  no slot of another bag may appear inside it; the only exception is a pinned item (FR-012).
  Each occupied slot MUST still appear exactly once in the window. As a result the category
  groups hold items from ordinary bags only, and the empty-slot area holds ordinary empty slots
  only.
- **FR-007**: Items in a specialty-bag block MUST keep the category colour they would have in a
  category group.
- **FR-008**: The blocks MUST look and be positioned the same whether "separate groups" is on or
  off; toggling it MUST change only the layout of the ordinary bags' groups.
- **FR-009**: Each block MUST be identified by one text-only entry in the window's legend (no
  colour swatch), shown in the client language, with English and Russian clients behaving the
  same. The entries MUST be in the same order as the blocks and come before the "Keyring" entry.
  An entry MUST be present only while its block is. A block MUST NOT get a header row, divider
  line or extra tooltip.
- **FR-009a**: An entry's text MUST be the short name of the bag's kind ("Reagent bag", "Soul
  bag", "Enchanting bag", "Quiver" and so on), taken from Bagger's own English and Russian texts. The
  kind MUST be decided by what the game reports about the bag in numbers, never by the bag's
  name or any other text in the client language. A bag whose kind has no name in Bagger MUST
  get the generic entry "Specialty bag". Bags of the same kind get entries with the same text.
- **FR-009b**: The bag kinds this client has MUST be confirmed in the game by the player before
  the feature is marked done; every confirmed kind MUST have a name in both languages.
- **FR-010**: Empty slots in a specialty-bag block MUST keep the specialty dimming and MUST NOT
  be counted in the free-slot footer, as before this feature.
- **FR-011**: Items in a block MUST be used, dragged, linked and sold like any item in the
  window, and Bagger MUST NOT act on any item except from the player's click.
- **FR-012**: The pinned-item rule (001 FR-018) MUST keep working: a pinned item lying in a
  specialty bag is shown first in the window and not in the bag's block.
- **FR-013**: When the character carries no specialty bag, the window MUST be laid out exactly
  as before this feature, with no extra row, gap, legend entry or error.
- **FR-014**: Contents changes (an item added to or removed from a specialty bag, a specialty bag
  equipped, removed or swapped) MUST update the blocks and the legend entries automatically; if
  the game forbids rearranging during combat, the re-layout MUST happen when combat ends and no
  item may become unusable or hidden in the meantime.
- **FR-015**: The Sort button's behaviour MUST NOT change: which items it moves, where it puts
  them and the order it produces inside each bag stay as in feature 003.
- **FR-016**: The keyring block MUST NOT change, apart from having the specialty-bag blocks
  above it.
- **FR-017**: This feature MUST NOT add a saved setting or a button; the "separate groups"
  setting, the window position and every other saved setting keep their meaning.
- **FR-018**: Which bags count as specialty bags MUST be decided the same way as before this
  feature, by what the game reports about the bag and never by the bag's name in the client
  language, so that English and Russian clients show the same blocks.

### Key Entities *(include if feature involves data)*

- **Specialty bag**: A carried bag that accepts only certain items (reagent bag, soul, herb,
  enchanting, quiver, ammo and similar bags). The keyring is not one of them here; it keeps its
  own block from feature 002.
- **Ordinary bag**: The backpack and any carried bag that accepts any item.
- **Specialty-bag block**: All slots of one specialty bag shown together as one section: items
  first, then empty slots; on its own row, after the ordinary bags' slots, before the keyring.
- **Bag kind**: What sort of specialty bag a bag is (reagent, soul, enchanting, quiver and so on), as
  the game reports it in numbers. Each known kind has a short English and Russian name.
- **Legend entry**: A text-only line in the legend that names one block by its bag's kind, or
  "Specialty bag" for a kind without a name.
- **Display mode**: The saved "separate groups" choice; governs only the ordinary bags' groups.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For a character carrying specialty bags, in both display modes, 100% of each
  specialty bag's slots are in that bag's block and 0 appear among the ordinary bags' slots,
  pinned items excepted (checked by a player in game and by the automated layout tests).
- **SC-002**: A player can tell how many items are in the reagent bag and how many of its slots
  are free by looking at one place in the window, without scanning the category groups.
- **SC-003**: Toggling "separate groups" never moves, hides or reorders a slot of a specialty-bag
  block (0 changes in the blocks between the two modes).
- **SC-004**: The number of text-only legend entries for specialty bags equals the number of
  specialty-bag blocks shown, for any inventory.
- **SC-005**: For a character with no specialty bag, the window is identical to the one before
  this feature (no extra row, gap or legend entry).
- **SC-006**: The free-slot footer value and the result of pressing Sort (the final content of
  every bag) are unchanged by this feature for any inventory.

## Assumptions

- Blocks follow bag order. On this client the reagent bag occupies the last bag slot, so with
  other specialty bags present it is the block directly above the keyring, as the player asked.
- The gap above a block is the one the keyring block already uses; no new setting controls it.
- Inside a block, items are shown in the order they lie in the bag (as keys are in the keyring
  block). After a sort that order is the sorted order, because feature 003 sorts the contents of
  each specialty bag inside that bag.
- The rule of 003 FR-007d that a group shows items from ordinary bags before items from
  specialty bags no longer has anything to apply to, since groups hold ordinary-bag items only.
  Likewise the "specialty empty slots after the ordinary ones" rule of 001 FR-014 is replaced by
  the blocks.
- A legend entry's text is the bag's kind name, not the bag's own item name; the player accepted
  that two bags of one kind get identical entries. The list of kinds this client has (it has
  bag kinds beyond the original game's) is not known from the development environment and is
  read in the game by the player.
- The legend's existing "specialty slot (not counted)" entry stays, since the dimming it
  explains stays.
- A block carries no visible header, divider or title (001 forbids section names as headers).
- Whether a bag is a specialty bag is already known to the window (features 001 and 003,
  including the reagent bag, which the game does not flag as a specialty bag by itself); this
  feature reuses that. The only new thing it reads about a bag is its kind, for the legend
  entry (FR-009a).
- Out of scope: any change to the Sort button's behaviour; the keyring block itself; bank bags;
  a setting to turn the blocks off; collapsing or reordering blocks; a single shared block for
  all specialty bags.
- Nothing can be run in the game from the development environment: the appearance of the blocks
  and legend entries is confirmed by the player with the in-game checklist of this feature.
