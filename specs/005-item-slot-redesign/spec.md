# Feature Specification: Item Slot Redesign

**Feature Branch**: `005-item-slot-redesign`

**Created**: 2026-12-20

**Status**: Draft

**Input**: User description: "Redesign frame items". Scoped with the user on 2026-12-20:
direction "match the client's slots"; parts that may change "slot background and border" and
"quality indication"; the category marker and the slot size and spacing were not selected and
stay as they are.

**Decision by the user after the in-game gates (2026-12-22)**: the client's own bags mark common
items too, with a grey frame, and poor items not at all. "Follow the client": common items get the
mark. The first version of this spec marked uncommon and better only.

**Starting point**: Feature 004 restyled the bag window after the client's own frames and left
the item slots untouched ("Item slots keep their current look"). Today a slot is a flat dark
square inside a thin blue-grey line drawn by the addon, with the item's quality shown only
where the client's button happens to provide a border for it. Next to the client-styled window
the slots look like they belong to a different interface.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Slots look like the client's own item slots (Priority: P1)

The player opens the bag window and sees item slots that look like the slots of the client's own
bags and character sheet: the same recessed slot background and the same slot border, on empty
and on filled slots alike. The slots and the window around them read as one interface.

**Why this priority**: This is the request. Without it the window keeps two visual styles.

**Independent Test**: Open the bag window beside one of the client's own windows that shows item
slots (character sheet, bank, or a default bag) and compare an empty slot and a filled slot in
each.

**Acceptance Scenarios**:

1. **Given** the bag window is open, **When** the player looks at an empty slot, **Then** it
   shows the client's empty-slot background inside the client's slot border, not a flat square
   in a thin line.
2. **Given** the bag window is open, **When** the player looks at a filled slot, **Then** the
   item icon sits inside the same slot border as an empty slot, and no second frame or line is
   drawn around it.
3. **Given** the bag window is open, **When** the player compares all slots, **Then** every slot
   (regular bags, specialty bags, keyring) has the same background and border.
4. **Given** the player hovers a slot or presses it, **When** the client's highlight appears,
   **Then** it lines up with the new slot border.

---

### User Story 2 - Item quality is shown the way the client shows it (Priority: P2)

The player sees an item's quality on its slot as the client shows it on its own item slots: a
border or glow around the icon in the quality's colour, grey for common items. Items the client
does not mark (poor quality) have no quality colour.

**Why this priority**: Quality at a glance is the most useful information a slot carries after the
icon; it must survive the restyle and be dependable on every slot.

**Independent Test**: Carry one item of each quality from poor to epic, open the window and check
each slot against the same item shown in a client window.

**Acceptance Scenarios**:

1. **Given** a common, uncommon, rare or epic (or higher) item in the bags, **When** the window is
   open, **Then** its slot shows a border or glow in that quality's colour, the same colour the
   client's bags use for that quality (grey for common).
2. **Given** a poor item, **When** the window is open, **Then** its slot shows no quality colour,
   only the normal slot border.
3. **Given** an item leaves a slot or is replaced by an item of another quality, **When** the
   window refreshes, **Then** the slot shows the quality of what is in it now, and an empty slot
   shows none.
4. **Given** an item with both a quality colour and a category marker, **When** the window is
   open, **Then** both are visible and can be told apart.

---

### User Story 3 - Nothing else about the slots changes (Priority: P1)

The player uses the bags exactly as before. Slots are the same size, in the same places and the
same order; the category markers, stack counts, cooldowns, the dimming of empty specialty-bag
slots and the look of a locked item are the same; clicking, dragging, splitting, linking and
using items works in and out of combat.

**Why this priority**: A restyle that moves slots, hides information or breaks item handling is
worse than no restyle.

**Independent Test**: Run the in-game checklists of features 001 to 004 on the restyled window;
every item passes unchanged.

**Acceptance Scenarios**:

1. **Given** the window before and after the update with the same bag contents, **When** the
   player compares them, **Then** the window size, the slot positions, the column count and the
   item order are identical.
2. **Given** the window is open in combat, **When** the bags change or the player uses, moves or
   links an item, **Then** it works as before and no error or blocked-action message appears.
3. **Given** items with a stack count, a running cooldown, a category marker, or a lock (picked
   up), **When** the window is open, **Then** each of these is shown as before and none is
   covered by the new border or quality colour.
4. **Given** an empty slot of a specialty bag, **When** the window is open, **Then** it is dimmed
   as before, on top of the new slot background.

---

### Edge Cases

- **Missing art**: if the client lacks the slot background, the slot border or the quality art,
  that piece falls back to a plain drawn version (dark square, thin line, thin line in the
  quality colour); the window opens and works, and the other pieces still use client art.
- **Art that does not fit the slot**: client art made for a different slot size is scaled to the
  slot; it does not spill over neighbouring slots or leave a gap inside the slot.
- **Quality not known yet**: when an item's data has not loaded, the slot shows no quality colour
  and gains it once the data arrives, without the player reopening the window.
- **Qualities above epic**: legendary and any higher quality the client defines get their client
  colour; a quality the client has no colour for shows none.
- **Quality colour next to category colour**: where a quality colour and a category colour are
  similar (for example both green), the marker and the quality border still differ by shape and
  place.
- **Reused slots**: a slot that held a coloured item and is reused for another item or for an
  empty slot never keeps the earlier colour.
- **Full inventory**: with the largest inventory (four large bags plus the keyring) opening and
  refreshing the window is not noticeably slower than before.
- **Combat**: the new art never delays or blocks opening, closing or refreshing in combat.
- **Both client languages**: ruRU and enUS look and behave the same.

## Requirements *(mandatory)*

### Functional Requirements

**Slot background and border**

- **FR-001**: Every item slot MUST show the client's own item-slot background, on empty and on
  filled slots (the icon covers it on filled slots).
- **FR-002**: Every item slot MUST show the client's own item-slot border around the icon area,
  identical on empty and filled slots.
- **FR-003**: The thin blue-grey line the addon draws around each slot today MUST be gone
  wherever the client's slot border is in use; a slot MUST never show two frames.
- **FR-004**: All slots (regular bags, specialty bags, keyring) MUST use the same background and
  border.
- **FR-005**: The client's hover and pressed highlights MUST keep working and MUST line up with
  the slot border.

**Quality indication**

- **FR-006**: A slot holding an item of a quality the client marks on its own item slots
  (common and above) MUST show a border or glow in the colour the client's bags use for that
  quality.
- **FR-007**: A slot holding a poor item, an item whose quality is not known, or no item MUST
  show no quality colour.
- **FR-008**: The quality indication MUST be present on every slot of the window in the same
  form; it MUST NOT depend on whether a particular slot happens to provide it.
- **FR-009**: The quality indication MUST follow the slot's current content after every refresh,
  including reused slots and items whose data arrives late.
- **FR-010**: The quality indication MUST NOT hide the item icon, the stack count, the cooldown,
  the category marker or the specialty-bag dimming.

**Fallback**

- **FR-011**: Each of the three pieces (background, border, quality indication) MUST fall back on
  its own to a plain drawn version when the client lacks its art; the choice is made once per
  session, not per slot.
- **FR-012**: The diagnostic output (`/bagger debug`) MUST say, for each of the three pieces,
  whether client art or the plain version is in use.

**Unchanged**

- **FR-013**: Slot size, spacing, positions, column count, window size, item order, both layouts,
  pinned items and the keyring section MUST NOT change.
- **FR-014**: The category marker and the category colours MUST stay as they are.
- **FR-015**: Stack count, cooldown display, the look of a locked item and the dimming of empty
  specialty-bag slots MUST stay as they are.
- **FR-016**: Everything the player can do with an item today (use, pick up, drag, split, link,
  sell at a vendor, tooltip) MUST work the same, in and out of combat; the addon still never acts
  on an item by itself.
- **FR-017**: The restyle MUST NOT add saved settings or an option to switch looks, and MUST
  behave identically on ruRU and enUS.

### Key Entities

- **Item slot**: one square of the window, bound to one bag position. Its look has layers, bottom
  to top: slot background, slot border, item icon, quality indication, category marker,
  specialty dimming, stack count. This feature changes the background, the border and the
  quality indication.
- **Slot look**: the session-wide choice, per piece, between client art and the plain version.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Side by side with a client window that shows item slots, a player cannot tell the
  bag window's empty slot background and slot border from the client's at normal viewing size.
- **SC-002**: 100% of slots holding a common or better item show that quality's colour, and
  0% of slots holding a poor item or nothing show one, checked with one item of each quality.
- **SC-003**: With the same bag contents, the window's size and every slot's position are
  identical before and after the update (0 units of difference).
- **SC-004**: 100% of the in-game checklist items of features 001 to 004 pass on the restyled
  window, in and out of combat.
- **SC-005**: No slot shows a stale quality colour after 20 moves, loots and stack merges in a
  row.
- **SC-006**: With client art removed from consideration (plain versions forced), the window
  still opens and every slot shows a background, a border and correct quality colours.
- **SC-007**: With the largest inventory, the window opens with no delay the player can notice
  compared with the previous version.

## Assumptions

- **Reference**: "the client's own item slots" means the slots of the client's default bag,
  bank and character windows on WoW Forever 1.60.1. Which art those use, and whether the client
  has a border-style or glow-style quality mark, is verified in game during planning; the spec
  accepts either form as long as it is the client's.
- **Quality threshold**: the client marks common and above (measured in game, 2026-12-22); poor
  items are not marked. No mark for poor items and no junk-coin icon are added.
- **No new information on slots**: no item level, no new-item glow, no upgrade arrow, no quest
  marker. Those would be separate features.
- **Category marker untouched**: the corner brackets keep their shape, colour and place. If the
  client's quality mark turns out to collide with them visually, that is resolved in planning
  without changing the brackets.
- **Slot size untouched**: client art is scaled to the current slot size rather than the slots
  being resized to the art.
- **No options**: there is no switch between the old and the new slot look.
- **Dependencies**: features 001 to 004 are in place; this feature changes only how their slots
  are drawn.
