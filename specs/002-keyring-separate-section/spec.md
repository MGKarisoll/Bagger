# Feature Specification: Keyring as a Separate Section

**Feature Branch**: `002-keyring-separate-section`

**Created**: 2026-12-19

**Status**: Draft

**Input**: User description: "keyring display bag in a window as separate category independently on display mode."

## Background

Feature 001 shows the keyring's slots inside the combined window as specialty slots after the
carried bags (001 FR-019). Today the keys are classified like any item (Miscellaneous) and, in the
default flat layout, they flow into the same continuous grid as everything else; only when the
player turns on "separate groups" do they land in a group of their own. A key is therefore easy to
miss among ordinary items, and the keyring's empty slots are scattered among other empty slots.

This feature makes the keyring a visually separate section of the window that behaves the same
whichever display mode ("separate groups" off or on) is active.

## Clarifications

### Session 2026-12-19

- Q: How should the player recognise the keyring block, given that keys have no colour of their own and the window shows no header above it? → A: A text-only "Keyring" entry in the legend (no colour swatch); the block is otherwise unmarked (no divider, header or extra tooltip).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Keyring is always its own section (Priority: P1)

A player who carries keys opens the combined window with "separate groups" **off** (the default,
flat grid). The keys do not blend into the item grid: the keyring forms its own block, starting on
a new row with a small gap above it, after all items and empty slots of the carried bags. The
keyring's empty slots are inside that block, not mixed with the bag's empty slots.

**Why this priority**: This is the whole feature. Keys are a different kind of thing from bag
contents, and today the flat layout hides that difference.

**Independent Test**: Carry at least one key, leave "separate groups" off, open the window; the keys
and the keyring's empty slots appear in a block that starts on its own row, apart from the item
grid.

**Acceptance Scenarios**:

1. **Given** "separate groups" is off and the character has keys, **When** the window is shown,
   **Then** the carried-bag items and empty slots form the continuous grid as before, and the
   keyring slots (keys first, then its empty slots) form a separate block that starts on a new row
   with a small gap above it.
2. **Given** "separate groups" is on, **When** the window is shown, **Then** the keyring block looks
   and is positioned exactly as in the previous scenario: after the last group of the carried
   bags, on its own row, with the same gap.
3. **Given** the player toggles "separate groups" in either direction, **When** the layout
   refreshes, **Then** the keyring block stays a separate block and only the layout of the other
   groups changes.
4. **Given** a key is added to or removed from the keyring, **When** the contents change, **Then**
   the block updates: the key appears (or disappears) inside the keyring block and never in the
   carried-bag grid.

---

### User Story 2 - Keyring block is clearly identified and counted correctly (Priority: P2)

The player can tell at a glance that the separate block is the keyring, and it does not disturb the
rest of the window's numbers or colours.

**Why this priority**: Separating the block is useful on its own (Story 1); recognising it and
keeping the counters honest polishes it.

**Independent Test**: Open the window with keys and empty keyring slots; hover the block's slots and
check the legend and footer.

**Acceptance Scenarios**:

1. **Given** the keyring block is shown, **When** the player looks at it, **Then** its slots are
   recognisable as keyring slots (the legend has a text-only "Keyring" entry with no colour swatch,
   and the empty keyring slots keep the specialty dimming from feature 001).
2. **Given** empty keyring slots exist, **When** the free-slot footer is shown, **Then** it still
   does not count the keyring's empty slots.
3. **Given** a key occupies a keyring slot, **When** the player right-clicks it, **Then** it works
   like any item (use, drag, link), and its colour bracket is the key's own category colour.

---

### User Story 3 - Characters without a keyring are unaffected (Priority: P3)

A character whose client reports no keyring, or a keyring with no slots, sees exactly the window
from feature 001, with no empty block, gap or error.

**Why this priority**: Protects the existing behaviour; no new value of its own.

**Independent Test**: Simulate a client without a keyring; the window matches the pre-feature layout.

**Acceptance Scenarios**:

1. **Given** the keyring is unavailable or reports no slots, **When** the window is shown in either
   mode, **Then** no keyring block, gap or row is added.

---

### Edge Cases

- Keyring with only empty slots (no keys): the block still appears, made of the dimmed empty slots.
- A pinned item (001 FR-018) that sits in the keyring: it still comes first in the window (001 rule
  stands); its slot is not shown a second time in the keyring block.
- Keyring grows (more slots after adding keys): the block grows by the new slots; the grid
  wraps at the column count like the rest of the window.
- Keyring block is narrower than a full row: it starts at the left edge and is not padded to a
  full row.
- Combat: a layout change that the game forbids during combat is deferred until combat ends, as in
  001 FR-014a; every key already shown stays visible and usable meanwhile (slots added by keyring
  growth in combat appear when combat ends, FR-010).
- Window already open when the keyring changes: the block refreshes without closing the window.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The keyring's slots MUST always be displayed as one separate block, regardless of the
  "separate groups" setting (off or on).
- **FR-002**: The keyring block MUST start on a new row, with the same small gap above it that
  "separate groups" uses between groups, and MUST be placed after every other slot of the carried
  bags (all groups and the empty bag slots).
- **FR-003**: Inside the block the keys MUST come first (in keyring slot order), followed by the
  keyring's empty slots.
- **FR-004**: No keyring slot (key or empty) may appear outside the block, and no carried-bag slot
  may appear inside it. Each occupied slot MUST still appear exactly once in the window.
- **FR-005**: The block MUST NOT change when the "separate groups" button is toggled; the toggle
  affects only the groups of the carried bags.
- **FR-006**: The keyring block MUST be identified by a text-only "Keyring" entry in the window's
  legend (no colour swatch, since keys keep their own category colours), with a name in the client
  language (English and Russian). The block MUST NOT get a header row, divider line or extra
  tooltip. The legend entry appears only when the keyring has slots (FR-009).
- **FR-007**: The empty keyring slots MUST keep the specialty dimming and MUST NOT be counted in the
  free-slot footer (as 001 FR-019).
- **FR-008**: Keys MUST keep their own category colour bracket; a key is still used, dragged and
  linked like any item, and Bagger MUST NOT act on any key except from the player's click.
- **FR-009**: When the keyring is unavailable or reports no slots, the window MUST be laid out as in
  feature 001, with no extra row, gap, legend entry or error.
- **FR-010**: Contents changes (a key added or removed, keyring growth) MUST move slots within the
  keyring block automatically; if the game forbids rearranging during combat, the re-layout MUST
  happen when combat ends and no key may become unusable or hidden in the meantime. The one
  exception is inherited from 001 FR-014a: on a client that forbids showing new item buttons in
  combat, a slot added by the keyring growing during combat (and a key placed in it) appears when
  combat ends.
- **FR-011**: The "separate groups" setting, window position and every other saved setting MUST keep
  their meaning; this feature adds no new saved setting and no new button.
- **FR-012**: The pinned-item rule (001 FR-018) and the keyring's availability check (001 FR-021)
  MUST keep working unchanged.

### Key Entities *(include if feature involves data)*

- **Keyring block**: The set of keyring slots shown together as one separate section: keys first,
  then empty slots; always after the carried-bag slots and on its own row.
- **Keyring slot**: A position in the keyring, empty or holding one key; always a specialty slot.
- **Display mode**: The saved "separate groups" choice (off by default); governs only the groups of
  the carried bags.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With keys in the keyring, in both display modes, 100% of keyring slots are in the
  separate block and 0 appear among carried-bag slots (checked by a player in game and by the
  automated layout tests).
- **SC-002**: A player sees the keyring block as set apart (own row, gap) on first look at the
  window in both display modes, and can confirm it is the keyring from the legend's "Keyring"
  entry.
- **SC-003**: Toggling "separate groups" never moves, hides or reorders a keyring slot (0 changes in
  the block between the two modes).
- **SC-004**: For a character with no keyring slots, the window layout is identical to feature 001's
  (no extra row, gap or entry).
- **SC-005**: The free-slot footer value is unchanged by this feature for any inventory.

## Assumptions

- The keyring block sits last in the window, after the carried bags, matching feature 001's order
  of "backpack, equipped bags, then keyring".
- The same gap size as between "separate groups" groups is used; no new setting controls it.
- The block carries no visible header, divider or title (001 forbids category names as headers); it
  is identified through the legend's text-only "Keyring" entry and the specialty dimming of its
  empty slots.
- A key keeps its Miscellaneous classification and colour; the keyring is a location-based section,
  not a new item category with its own colour bracket.
- The keyring's empty slots are never counted as free bag slots (001 FR-019 stands).
- Out of scope: sorting inside the keyring, bank or other characters' keyrings, a setting to turn
  the separate block off, collapsing the block.
