# Feature Specification: Inventory Frame Redesign

**Feature Branch**: `004-inventory-frame-redesign`

**Created**: 2026-12-20

**Status**: Draft

**Input**: User description: "Redesign inventory frame with the following style" plus a screenshot
of the WoW Forever client's combined map and quest log window (ruRU client).

**Reference style (read from the screenshot)**: The reference window is a dark panel inside a thin
grey metallic border. Its parts:

- **Border**: a narrow, bevelled, grey metal edge on all four sides with small corner pieces.
- **Title bar**: a strip across the top, darker than the body, with small light text.
- **Corner medallion**: a round, ring-framed icon in the top-left corner that overlaps the border.
- **Title-bar buttons**: small square buttons at the top right, red with a gold glyph and a gold
  rim (the close cross and one more button beside it).
- **Body**: near-black, slightly see-through, with content set in from the border by an even
  margin.
- **Counter box**: a short numeric readout ("26/40") in its own small box with a thin border.
- **Text colours**: gold-yellow for titles and names, white for details, grey for inactive text.
- **Secondary buttons**: square, dark, with a thin gold rim and a gold icon.

**Decisions by the user after the in-game gates (2026-12-20)**: on this client the game's frame art
is bronze-gold, not grey; "the bronze-gold border is fine". The corner ring is smaller than the
reference's and drawn separately from the border. First a flat gold one ("use the drawn ring at 42/38"); after
seeing the window, the game's own ring art at 50 units ("use default frame icon ring instead of
golden", "`/run BSZ(50,16,-12)` looks good"). The title-bar buttons have no border and no
fill, unlike the reference's secondary buttons, and are 16 units ("remove border for title buttons",
"use 16", "remove the dark fill behind the buttons"). The close button is larger, 28 units, at the
top-right corner (the user's own tested command, 0 across and 3 up).
The free-slot count has no box, unlike the reference's counter ("remove border for free items
count"; asked whether the dark background goes too: "Remove both").

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The bag window looks like the game's own windows (Priority: P1)

The player opens Bagger. Instead of a flat dark rectangle with loose text, they see a window built
like the reference: a grey metallic border, a dark title bar with the window name, a round bag
icon in the top-left corner, a red-and-gold close button at the top right, and a near-black body
holding the item slots.

**Why this priority**: This is the request. The frame, the title bar and the body are what the
player sees first, and they carry the look on their own.

**Independent Test**: Open the bag window next to the game's map and quest log window and compare
border, title bar, corner icon, close button and body colour by eye.

**Acceptance Scenarios**:

1. **Given** the bag window is closed, **When** the player opens it, **Then** it shows a metallic
   border on all four sides, a title bar with the window name, a round bag icon in the top-left
   corner and a dark body.
2. **Given** the bag window and the game's map and quest log window are both open, **When** the
   player compares them, **Then** border, title bar, corner icon and close button read as the same
   visual family.
3. **Given** the window is open, **When** the player looks at the item slots, **Then** every slot
   sits inside the body with an even margin and none touches or overlaps the border, the title bar
   or the footer.
4. **Given** the window is open, **When** the player clicks the close button or presses Escape,
   **Then** the window closes as it does today.

---

### User Story 2 - Buttons and readouts match the new frame (Priority: P2)

The sort, groups and legend buttons in the title bar, the free-slot counter and the money readout
are drawn in the same style as the frame: square buttons with a clear hover state, the
counter as plain text without a box, and text in the reference colours.

**Why this priority**: A new border around old controls looks unfinished, but the window is
already usable and recognisably restyled without this.

**Independent Test**: Open the window and check each control against the reference: shape,
hover highlight, text colour; then use each control and check that it does what it did before.

**Acceptance Scenarios**:

1. **Given** the window is open, **When** the player looks at the title bar, **Then** the sort,
   groups and legend buttons are square, share one size and one style, and sit in a row to the
   left of the close button.
2. **Given** the player hovers any title-bar button, **When** the pointer is over it, **Then** the
   button shows a highlight and its tooltip, as it does today.
3. **Given** the groups option is on, **When** the player looks at the groups button, **Then** its
   on state is visibly different from its off state.
4. **Given** a sort is running, **When** the player looks at the sort button, **Then** it still
   looks busy, as it does today.
5. **Given** the window is open, **When** the player looks at the footer, **Then** the free/total
   slot count is shown as plain text, without a box, at the left and the money at the right, both fully
   inside the border.

---

### User Story 3 - The legend panel matches the window (Priority: P3)

The player opens the category legend. The panel uses the same border, body colour and text colours
as the bag window, so the two read as one addon.

**Why this priority**: The legend is opened rarely; a mismatch there is a blemish, not a blocker.

**Independent Test**: Open the legend beside the bag window and compare border, body and text
colours.

**Acceptance Scenarios**:

1. **Given** the bag window is open, **When** the player opens the legend, **Then** the legend
   panel has the same border and body style as the bag window.
2. **Given** the legend is open, **When** the player reads it, **Then** the title is in the title
   colour, the rows are in the detail colour, and every category colour swatch shows the same
   colour as before.

---

### User Story 4 - Nothing else changes (Priority: P1)

The player uses the restyled window exactly as before: items are in the same order, category
colours and markers are the same, clicking, dragging and using items works in and out of combat,
the window stays where the player left it, and both layouts (flat and separate groups) still work.

**Why this priority**: A restyle that breaks item handling or combat use is worse than no restyle.

**Independent Test**: Run the existing in-game checklists of features 001 to 003 against the
restyled window; every item passes unchanged.

**Acceptance Scenarios**:

1. **Given** a character with a saved window position, **When** the player logs in after the
   update and opens the window, **Then** it appears at the saved position.
2. **Given** the window is open in combat, **When** the player uses, moves or links an item,
   **Then** it works and no "action blocked" message appears.
3. **Given** the window is opened, closed or refreshed in combat, **When** the player watches the
   chat and error frame, **Then** no error appears.
4. **Given** the same bags before and after the update, **When** the player compares the windows,
   **Then** the item order, the number of columns, the category colours, the dimming of specialty
   slots and the keyring section are the same.
5. **Given** the player drags the window by its title bar or body, **When** they release it,
   **Then** it stays there and the position is remembered.

---

### Edge Cases

- **Smallest and largest inventory**: with only the backpack, and with four large bags plus the
  keyring, the border, title bar and footer stay intact and the body grows or shrinks with the
  number of rows.
- **Narrow window**: when the window is at its narrowest, the title, the three buttons, the close
  button and the corner icon do not overlap; the title is shortened before anything overlaps.
- **Long money amounts and long counts**: a large gold amount and a three-digit slot count both
  fit in the footer without touching each other or the border.
- **Corner icon and screen edge**: the corner icon overlaps the border; the window still cannot be
  dragged so far that the icon or the close button leaves the screen.
- **Window scale**: at every window scale the addon uses today, border pieces stay joined (no
  gaps or doubled lines at the corners).
- **Missing art**: if a piece of game art the style relies on is not present in the client, that
  piece falls back to a plain dark panel or plain button, and the window still opens and works.
- **Both client languages**: the ruRU and enUS titles and tooltips fit; no text is cut off in the
  title bar or the legend.
- **Combat**: the new decoration never delays or blocks opening, closing or refreshing the window
  in combat.

## Requirements *(mandatory)*

### Functional Requirements

**Frame**

- **FR-001**: The bag window MUST have a narrow grey metallic border on all four sides, with
  corner pieces, in the style of the reference (the client's own art, whatever its exact tint).
- **FR-002**: The bag window MUST have a title bar across the top, visually separate from the
  body, showing the window name in the client language.
- **FR-003**: The bag window MUST show a round, ring-framed bag icon in the top-left corner,
  overlapping the border as in the reference.
- **FR-004**: The body of the window MUST be near-black and slightly see-through, and the item
  slots MUST be set in from the border by an even margin on the left, right and bottom.
- **FR-005**: The close button MUST be drawn in the reference style (red with a gold cross and
  rim) at the top-right corner and MUST close the window as it does today.

**Controls and readouts**

- **FR-006**: The sort, groups and legend buttons MUST be square, of one size and one style
  (icon or letter only, without a border or a fill), placed in a row left of the close button.
- **FR-007**: Each title-bar button MUST keep its current action, tooltip, hover highlight and
  state display (groups on/off, sort busy).
- **FR-008**: The free/total slot count MUST be shown in the footer at the left, inside the border, as
  plain text without a border or a background.
- **FR-009**: The money readout MUST stay in the footer at the right, inside the border.
- **FR-010**: Text MUST follow the reference colours: gold-yellow for the window title and the
  legend title, white for readouts and legend rows, grey for inactive or dimmed text.

**Legend**

- **FR-011**: The legend panel MUST use the same border, body colour and text colours as the bag
  window.

**Unchanged behaviour**

- **FR-012**: The redesign MUST NOT change which items are shown, their order, the number of
  columns, the two layouts, the pinned items, the keyring section, or the dimming of specialty
  slots.
- **FR-013**: Category colours and the category markers on item slots MUST stay as they are and
  MUST remain clearly visible against the new body colour.
- **FR-014**: Everything the player can do with an item today (use, pick up, drag, split, link,
  sell at a vendor) MUST work the same, in and out of combat.
- **FR-015**: The saved window position MUST be kept across the update, and the window MUST remain
  draggable and kept on screen, including the corner icon and the close button.
- **FR-016**: The window size MUST still follow the number of slots; the border, title bar and
  footer MUST stay intact at every size and at every window scale used today.
- **FR-017**: The redesign MUST NOT add new functions to the window: no search box, no
  collapsible sections, no scrollbar, no tabs, no new buttons.
- **FR-018**: The redesign MUST NOT add new saved settings; the player has nothing to configure.
- **FR-019**: If a piece of game art the style relies on is missing in the client, that piece MUST
  fall back to a plain equivalent, without an error, and the window MUST remain fully usable.
- **FR-020**: The redesign MUST look and behave the same on ruRU and enUS clients.
- **FR-021**: Opening, closing and refreshing the window MUST produce no error and no "action
  blocked" message, in or out of combat.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With the bag window open beside the game's map and quest log window, each of these
  five parts matches the reference by eye: border, title bar, corner icon, close button, body.
- **SC-002**: 100% of the in-game checklist items of features 001, 002 and 003 pass on the
  restyled window without any change to the checklists.
- **SC-003**: With the smallest inventory (backpack only) and the largest (four of the largest
  bags plus the keyring), no item slot, button or readout overlaps the border, the title bar, the
  footer or another control.
- **SC-004**: Over a play session of at least 30 minutes that includes combat, opening and closing
  the window at least 20 times produces zero errors and zero "action blocked" messages.
- **SC-005**: Opening the window feels as immediate as before: the player sees no added delay.
- **SC-006**: All six category colours are told apart at a glance on the new body colour, as they
  were on the old one.
- **SC-007**: After the update, the window opens at the position saved before the update, for
  every character that had one.

## Assumptions

- **Style, not function.** The screenshot is a style reference only. Its functional parts that
  the bag window does not have (search box, collapsible list headers, scrollbar, zone dropdown,
  side tabs, checkboxes, the second title-bar button) are out of scope. A search box in
  particular would be a separate feature.
- **What is restyled.** The bag window (border, title bar, body, footer), its three title-bar
  buttons, the close button, the free-slot counter, the money readout's placement, and the legend
  panel. Item slots keep their current look; only the body colour behind them changes.
- **No section headers.** The separate-groups layout has no headers today and gets none.
- **Corner icon.** The corner medallion shows a bag icon (the addon's own icon). It is decoration
  only: it has no click action.
- **Button faces.** The sort button keeps the default clean-up icon. The groups and legend buttons
  keep their current faces unless a fitting icon exists in the client; choosing icons is left to
  planning.
- **Game art.** The look is built from art that ships with the WoW Forever client, the same art
  the reference window uses, so the bag window follows the client's own style. Which pieces exist
  in the client is verified in game during planning.
- **Size.** The window may become slightly larger than today to make room for the border, the
  title bar and the footer; the item slot size and the column count do not change.
- **No options.** There is no switch between the old and the new look.
- **Dependencies.** Features 001 (combined window), 002 (keyring section) and 003 (sort button)
  are in place; this feature changes only how their window is drawn.
