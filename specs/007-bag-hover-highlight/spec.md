# Feature Specification: Bag Hover Highlight

**Feature Branch**: `007-bag-hover-highlight`

**Created**: 2026-12-23

**Status**: Draft

**Input**: User description: "Bag hover highlight. While the Bagger window is open, hovering the mouse over one of the game's own bag bar buttons (the backpack, each equipped bag slot including the reagent bag slot, and the keyring button) makes every slot belonging to that bag glow in the Bagger window, filled and empty alike, wherever those slots sit (category groups, the empty area, a specialty-bag block or the keyring block). Slots of other bags are left unchanged, and the glow disappears as soon as the mouse leaves the button or the window closes. Nothing happens when the Bagger window is closed. Out of scope: any new bag bar or bag icons inside the Bagger window, dimming of other slots, settings to configure the highlight, and any change to what clicking a bag button does."

## Background

The combined window (feature 001) shows the slots of all carried bags together, arranged by
item category and not by bag. That is its purpose, but it hides one fact the game's separate
bag windows used to show: which bag a slot belongs to. A player who wants to swap a bag for a
bigger one, or to see what a particular bag holds before replacing it, cannot tell which of the
slots in the window would be affected.

The game's own bag bar (the backpack button, the bag slot buttons and the keyring button) is
still on screen. This feature links it to the window: pointing at a bag on the bag bar shows,
in the Bagger window, which slots are that bag's.

## Clarifications

### Session 2026-12-23

- Q: When the Bagger window opens while the mouse is already resting on a bag bar button (most often because the player just clicked the backpack or keyring button to open it), should that bag's slots glow straight away? → A: Yes. The slots glow at once whenever the window opens with the mouse on a bag button, including when the click on that button is what opened the window (FR-011).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Pointing at a bag shows which slots are its own (Priority: P1)

A player has the Bagger window open and moves the mouse over one of the bag buttons on the
game's bag bar: the backpack or any bag slot that has a bag in it. Every slot of that bag glows
in the Bagger window, whether it holds an item or is empty, and wherever the window has placed
it: in a category group, among the pinned items, or in the empty area. Slots of every other bag
look exactly as before. When the mouse leaves the button the glow is gone at once; moving on to
another bag button moves the glow to that bag's slots.

**Why this priority**: This is the feature. Ordinary bags are the ones whose slots the window
scatters across category groups, so they are where the player most needs to be shown which
slots belong together.

**Independent Test**: With the window open and at least two ordinary bags carried, point at one
bag's button and count the glowing slots: the count equals the bag's size, the glowing items are
the ones lying in that bag, and no slot of another bag glows. Move the mouse away and the glow
is gone.

**Acceptance Scenarios**:

1. **Given** the Bagger window is open, **When** the player moves the mouse over the backpack
   button, **Then** every backpack slot glows in the window, filled and empty, and no other slot
   changes.
2. **Given** the window is open and a bag slot holds an ordinary bag, **When** the player moves
   the mouse over that bag slot's button, **Then** every slot of that bag glows: its items
   inside whichever category groups they sit in, and its empty slots in the empty area.
3. **Given** a bag's slots are glowing, **When** the mouse leaves the bag button, **Then** the
   glow disappears at once and the window looks exactly as it did before the hover.
4. **Given** a bag's slots are glowing, **When** the player moves the mouse straight on to
   another bag button, **Then** the first bag's slots stop glowing and the second bag's slots
   glow; at no time do two bags glow together.
5. **Given** "separate groups" is on or off, **When** the player hovers a bag button, **Then**
   the same slots glow in both display modes; only their positions differ, as the layout
   differs.
6. **Given** the player hovers a bag button, **When** the glow is shown, **Then** no slot moves,
   no item changes place and the bag button's own tooltip and highlight appear as they do
   without Bagger's glow.

---

### User Story 2 - Specialty bags and the keyring light up their blocks (Priority: P2)

The same gesture works for the bags that have their own blocks. Pointing at the button of a
bag slot that holds a specialty bag (including the reagent bag slot) makes every slot of that
bag's block glow. Pointing at the keyring button makes every slot of the keyring block glow.

**Why this priority**: The player asked for every bag bar button to work, the keyring included.
These bags already sit in their own blocks (features 002 and 006), so the glow adds less than it
does for ordinary bags, but it makes the gesture uniform and tells the player which block
belongs to which button, which matters with two specialty bags of the same kind.

**Independent Test**: With a reagent bag (or another specialty bag) carried and a keyring on the
character, open the window, point at the specialty bag's button and then at the keyring button;
each time exactly the slots of the matching block glow.

**Acceptance Scenarios**:

1. **Given** the window is open and a bag slot holds a specialty bag, **When** the player
   hovers that bag slot's button, **Then** every slot of that bag's specialty-bag block glows,
   items and dimmed empty slots alike, and no slot outside the block glows (a pinned item lying
   in that bag excepted, see FR-005).
2. **Given** the character carries a reagent bag, **When** the player hovers the reagent bag
   slot's button, **Then** every slot of the reagent bag's block glows.
3. **Given** the keyring block is shown in the window, **When** the player hovers the keyring
   button, **Then** every slot of the keyring block glows and no other slot does (a pinned item
   lying in the keyring excepted, see FR-005).
4. **Given** two specialty bags of the same kind are carried, **When** the player hovers one of
   their buttons, **Then** only that bag's block glows, not the other's.

---

### User Story 3 - The highlight never gets in the way (Priority: P3)

The glow is only a visual hint that exists while it is useful. It appears only when the Bagger
window is open, it never stays behind, it follows the bag's contents if they change while the
mouse rests on the button, and it works the same in and out of combat without ever causing an
"action blocked" message. Clicking a bag button does what it did before.

**Why this priority**: Stories 1 and 2 deliver the value; this story protects everything
around them. A highlight that sticks, shows the wrong slots after a change, or disturbs combat
or the bag buttons would be worse than no highlight.

**Independent Test**: Hover bag buttons with the window closed (nothing happens and no error);
close the window while hovering and reopen it away from the bag bar (no glow left); move an
item into the hovered bag while hovering (its slot glows); repeat the hover during combat (the
glow appears and disappears, items stay usable, no blocked-action message).

**Acceptance Scenarios**:

1. **Given** the Bagger window is closed, **When** the player hovers any bag bar button,
   **Then** nothing changes on screen because of Bagger and no error is raised.
2. **Given** a bag's slots are glowing, **When** the window closes (by its close button, a key
   or the game closing it), **Then** the glow is gone, and when the window is next opened with
   the mouse away from the bag bar no slot glows.
3. **Given** the mouse already rests on a bag button, **When** the Bagger window opens
   (whether by a key, by the game, or by the player's click on that same button), **Then** that
   bag's slots glow at once, without the player having to move the mouse off and on again.
4. **Given** a bag's slots are glowing, **When** the bag's contents change (an item is added,
   removed or moved, or the bag is swapped for another), **Then** after the window refreshes
   the glow is on exactly the slots that now belong to the hovered button's bag.
5. **Given** the player is in combat with the window open, **When** the player hovers a bag
   button and moves away, **Then** the glow appears and disappears as out of combat, every item
   stays clickable and usable, and the game shows no "action blocked" message.
6. **Given** the window is open, **When** the player clicks, right-clicks or drags an item onto
   a bag button, **Then** the button does exactly what it did before this feature.
7. **Given** a bag slot with no bag in it, **When** the player hovers its button, **Then** no
   slot glows.

---

### Edge Cases

- An empty bag slot (no bag equipped) is hovered: nothing glows; a glow from a previously
  hovered bag does not stay.
- The hovered bag is completely full, or completely empty: all of its slots glow all the same.
- A pinned item (001 FR-018) lies in the hovered bag: its slot glows where it is shown, among
  the pinned items, because it is a slot of that bag.
- The hovered bag is a specialty bag whose empty slots are dimmed (001 FR-014, 006 FR-010): the
  glow is still clearly visible on the dimmed slots, and the dimming returns unchanged when the
  glow ends.
- A glowing slot holds an item with a quality border, a category colour, a stack count, a
  cooldown or a locked (greyed) state: all of these stay visible and unchanged under the glow.
- The character has no keyring, or the keyring block is not shown: hovering the keyring button
  (if the game shows one) makes nothing glow.
- The mouse moves quickly across several bag buttons: the glow follows the button under the
  mouse and ends on the last one; no earlier bag is left glowing.
- The window is closed while a bag button is hovered and reopened later: no glow from the
  earlier hover remains.
- The bag bar is hidden or collapsed by the game's interface: the feature simply has nothing
  to hover; no error.
- A bag is equipped into or removed from a bag slot while its button is hovered: after the
  window refreshes the glow matches the bag now in that slot (none if the slot is now empty).
- A sort (feature 003) is running while a bag button is hovered: the glow stays on the slots of
  that bag while items move through them; the sort is not disturbed.
- A layout change is deferred because of combat (001 FR-014a): the window counts as not yet
  refreshed until the deferred layout is applied. Until then the glow is shown on the slots as
  they are currently displayed; when the deferred layout is applied the glow is corrected as
  FR-014 requires.
- The player drags an item (it is on the cursor) over a bag button, for example to drop it into
  that bag: the bag's slots glow as for any hover, and the drop works exactly as before
  (FR-016).
- Bank, vendor or mail is open together with the Bagger window: the highlight works the same;
  bank bag buttons are not hover sources.
- The mouse is over a bag button at login or after an interface reload while the window is
  closed: nothing glows and no error is raised.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: While the Bagger window is open, hovering the mouse over a bag button of the
  game's own bag bar MUST make every slot of that button's bag glow in the Bagger window. The
  hover sources are: the backpack button, the button of every bag slot that holds a bag
  (the reagent bag slot included) and the keyring button.
- **FR-002**: The glow MUST cover all slots of the hovered bag, those holding an item and those
  that are empty. The number of glowing slots MUST equal the number of that bag's slots shown
  in the window.
- **FR-003**: The glow MUST be shown on the bag's slots wherever the window places them: in
  category groups, among the pinned items, in the empty area, in a specialty-bag block or in
  the keyring block, in both display modes ("separate groups" on and off).
- **FR-004**: Slots that do not belong to the hovered bag MUST NOT change in any way: no glow,
  no dimming, no fading and no movement.
- **FR-005**: A pinned item (001 FR-018) lying in the hovered bag MUST glow in its pinned
  position, since its slot belongs to that bag.
- **FR-006**: Hovering the keyring button MUST make every slot of the keyring block glow and no
  other slot (a pinned item lying in the keyring excepted, see FR-005). When the keyring block
  is not shown, hovering the keyring button MUST do nothing.
- **FR-007**: The glow MUST disappear as soon as the mouse leaves the bag button, and the
  window MUST then look exactly as it did before the hover.
- **FR-008**: At most one bag MUST be highlighted at a time. Moving the mouse from one bag
  button to another MUST move the glow to the other bag's slots.
- **FR-009**: When the Bagger window is closed, hovering a bag button MUST have no effect from
  Bagger: nothing shown, nothing opened and no error.
- **FR-010**: When the Bagger window closes, any glow MUST end. A glow MUST NOT be left over
  when the window is opened again with the mouse away from the bag buttons.
- **FR-011**: If the mouse is already on a bag button when the Bagger window opens, that bag's
  slots MUST glow at once, without the player having to move the mouse off and on again. This
  applies however the window was opened, including when the player's click on that same bag
  button opened it.
- **FR-012**: Hovering the button of a bag slot that holds no bag MUST NOT make any slot glow.
- **FR-013**: The glow MUST be clearly visible on a filled slot, on an ordinary empty slot and
  on a dimmed empty specialty slot, and MUST be distinguishable at a glance from the item
  quality border, the category colours and the game's own mouse-over highlight of an item
  slot. It MUST NOT hide the item icon, stack count, quality border, category colour, cooldown
  or locked state of a slot.
- **FR-014**: While a bag button stays hovered and the window's contents refresh (an item
  added, removed or moved, a bag equipped, removed or swapped, a sort in progress, the display
  mode toggled), the glow MUST afterwards be on exactly the slots that then belong to the bag
  of the hovered button, and on none if that bag slot is now empty. A layout change deferred
  because of combat (001 FR-014a) counts as not yet refreshed: until it is applied the glow
  stays on the slots as currently displayed, and it MUST be corrected when the deferred layout
  is applied.
- **FR-015**: The highlight MUST behave the same in combat as out of combat, and showing or
  removing it MUST NOT cause an "action blocked" message, make any item unusable or
  unclickable, or disturb the game's own bag buttons. It MUST NOT depend on any change the game
  forbids during combat.
- **FR-016**: The feature MUST NOT change what the bag buttons do: their clicks, right-clicks,
  drag-and-drop of bags and items, their tooltips and their own highlight stay as they are.
- **FR-017**: The highlight MUST be visual only. Bagger MUST NOT move, use, sell, delete or
  otherwise act on any item because of a hover, and MUST NOT rearrange, scroll or resize the
  window.
- **FR-018**: The highlight MUST react only to the mouse entering and leaving a bag button, to
  the Bagger window opening and closing (FR-010, FR-011) and to the window's existing
  refreshes; it MUST NOT cause any noticeable delay or stutter, and
  it MUST NOT do continuous background work while no bag button is hovered.
- **FR-019**: The feature MUST NOT add bag buttons, a bag bar or bag icons to the Bagger
  window, MUST NOT add a setting, saved value, button or slash command, and MUST NOT add a
  legend entry or tooltip text.
- **FR-020**: Which slots belong to which bag MUST be decided by what the game reports about
  the bags, never by a bag's name or any other text in the client language, so that English
  and Russian clients behave identically.
- **FR-021**: The feature MUST work with the game's own interface alone, with no other addon
  installed, and MUST NOT raise an error when a bag button it expects is absent or hidden.
- **FR-022**: The bag bar buttons this client actually has (backpack, bag slots, reagent bag
  slot, keyring) MUST be confirmed in the game by the player before the feature is marked
  done; a button the client does not have is simply not a hover source.

### Key Entities *(include if feature involves data)*

- **Bag bar button**: One of the game's own buttons that stands for a carried container: the
  backpack button, a bag slot button (the reagent bag slot included) or the keyring button.
  Bagger does not create, move or restyle these buttons.
- **Hovered bag**: The container whose bag bar button the mouse is currently over; there is
  none when the mouse is elsewhere or over the button of an empty bag slot.
- **Slot**: One place in a bag as shown in the Bagger window, holding an item or empty. Every
  slot belongs to exactly one bag (the backpack, a carried bag or the keyring).
- **Glow**: The temporary visual mark on every slot of the hovered bag. It exists only while a
  bag is hovered and the window is open, and it is never saved.
- **Specialty-bag block / keyring block / empty area / category group / pinned items**: The
  places where the window shows slots, as defined in features 001, 002 and 006. This feature
  does not change them.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every bag bar button with a bag behind it, the number of glowing slots while
  it is hovered equals the number of that bag's slots shown in the window (FR-002), and 0
  slots of any other bag glow (checked by the
  player in game for the backpack, each carried bag, the reagent bag and the keyring, in both
  display modes).
- **SC-002**: A player can answer "which slots and items are in this bag?" for any carried bag
  with one mouse movement and without opening any other window.
- **SC-003**: The glow appears and disappears with no delay the player can perceive when the
  mouse enters or leaves a bag button, also with a full inventory.
- **SC-004**: After the mouse has left the bag bar or the window has been closed and reopened,
  0 slots glow, in 100% of attempts, including fast sweeps across all bag buttons.
- **SC-005**: With the Bagger window closed, hovering the bag buttons produces no visible
  change from Bagger and no error.
- **SC-006**: Hovering bag buttons during combat produces 0 "action blocked" messages and 0
  script errors, and every item in the window stays usable.
- **SC-007**: Every bag button does on click, right-click and drag exactly what it did before
  this feature, and the window's layout, free-slot footer, legend and Sort result are
  identical with and without the feature when no bag button is hovered.

## Assumptions

- "The game's own bag bar buttons" means the default interface's backpack button, bag slot
  buttons (the reagent bag slot among them) and keyring button. Bag buttons drawn by other
  addons, the bank's bag buttons and the bag icons of other windows are not hover sources.
- The exact set and naming of bag bar buttons on the WoW Forever client is not known from the
  development environment; the player confirms it in game (FR-022). A button that does not
  exist on this client is left out without changing the rest of the feature.
- The look of the glow (its colour, thickness and whether it is steady or animated) is a
  design detail for the plan. It is one fixed look for all bags, not coloured per bag, and it
  must meet FR-013. A steady glow is assumed.
- The glow is drawn on top of a slot's existing look and removes nothing from it; in
  particular the dimming of empty specialty slots and the item quality border stay.
- A pinned item is shown once, in its pinned position (001 FR-018, 006 FR-012); it glows there
  when its bag is hovered. As a result, for a specialty bag holding a pinned item one glowing
  slot lies outside the bag's block.
- Hovering a bag slot button with no bag in it shows nothing, because no slots belong to it.
- The highlight is one-directional: hovering a slot in the Bagger window does not mark its bag
  on the bag bar. That reverse link is out of scope.
- If opening the Bagger window by clicking a bag button leaves the mouse on that button, the
  bag's slots glow at once (FR-011). The player confirmed this as the intended behaviour
  (Clarifications, 2026-12-23).
- The highlight needs nothing saved and has no setting; it is always on while the window is
  open.
- Out of scope, as agreed with the player: any bag bar or bag icons inside the Bagger window;
  dimming or fading of the other bags' slots; settings to configure or turn off the highlight;
  any change to what clicking a bag button does. Also out of scope: bank bags, a reverse
  highlight from slot to bag button, per-bag colours, and any change to the layout, the legend,
  the footer or the Sort button.
- Nothing can be run in the game from the development environment: the appearance and
  behaviour of the glow are confirmed by the player with the in-game checklist of this
  feature, including the combat check.
