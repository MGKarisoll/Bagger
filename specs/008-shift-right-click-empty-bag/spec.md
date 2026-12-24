# Feature Specification: Empty a Bag with Shift+Right-Click

**Feature Branch**: `008-shift-right-click-empty-bag`

**Created**: 2026-12-24

**Status**: Approved, amended 2026-12-24

**Input**: User description: "Shift+right-clicking one of the four equipped bag slots or the reagent bag slot on the game's bag bar moves that bag's items into the player's other carried bags, so the bag can be taken off or replaced. It works only while the Bagger window is open; with the window closed Bagger does nothing on that click. Items first top up partial stacks of the same item, then go to a free slot in a matching specialty or reagent bag, then to an ordinary bag or the backpack. If not everything fits, Bagger moves what it can and says in chat how many items stayed behind. Like sorting, it doesn't run in combat and stops cleanly if interrupted. Out of scope: emptying the backpack or keyring, moving items to the bank, and taking the bag off automatically."

## Background

A bag has to be empty before the player can take it off or replace it. The combined window
(feature 001) scatters a bag's items over category groups. Feature 007 shows which items are in
a bag; the player still has to move each one out by hand.

This feature does that with one click on the bag's own button on the game's bag bar. It reuses
the rules of the sort (feature 003) for moving items safely.

## Clarifications

### Session 2026-12-24

Decisions the player made before this specification was written:

- Q: Which buttons empty their bag? → A: The four equipped bag slots and the reagent bag slot on the game's own bag bar. The backpack and keyring buttons do nothing new.
- Q: What happens when the other bags lack room for everything? → A: Bagger moves what fits.
- Q: Where may the items go? → A: Matching specialty bags first, then ordinary bags and the backpack.
- Q: Should moved items top up partial stacks of the same item? → A: Yes, before free slots are used.
- Q: Does it work with the Bagger window closed? → A: No, only while the window is open.

Decisions made during clarification:

- Q: While Bagger is already sorting or emptying a bag, what does Shift+right-clicking a bag button do? → A: It stops the current work and starts nothing, like a click on the sort button (FR-014).
- Q: What does the number in "N items stayed behind" count? → A: Occupied slots; a stack, or the rest of one, counts as one (FR-016).

Decisions made after the checklist review:

- Q: What happens when a spell or item effect (an enchant, disenchanting, a sharpening stone) is waiting for a target item? → A: Emptying does not start, or a running one stops, and a message says why (FR-012, FR-013).
- Q: May a bag that refused to top up a stack still take the item in a free slot? → A: Yes, in the same run. A bag that refused the item in a free slot is not tried again for free slots (FR-008).

### Session 2026-12-24 (after the player's test in the game)

The feature was built and works. After trying it, the player agreed to exactly these three changes:

- Q: Which ordinary bag gives its free slots first? → A: The backpack comes last, after every other ordinary bag, because the bag taken off needs a free slot, most conveniently in the backpack. Topping up stacks and specialty bags stay as they are (FR-007).
- Q: Where does the window show the slots of the bag just emptied? → A: Last among the empty slots, because a bag cannot be put into itself and its slots could be the first ones shown (FR-026).
- Q: May the window be laid out again after every move of a run? → A: No. Every slot keeps its place until the run ends, its contents are updated in place, and the window is laid out once at the end (FR-024, FR-025). The sort's display does not change.

The player then agreed to one more change:

- Q: Does the window show bag changes in combat at once, also without an emptying? → A: Yes. The contents and the free-slot count are updated in place, and no slot moves until combat ends (FR-027).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Empty a bag with one click (Priority: P1)

The player wants to replace a bag with a bigger one. With the Bagger window open, they hold Shift
and right-click that bag's button on the game's bag bar. Bagger moves the bag's items, one after
another, into the other carried bags. The bag is then empty, and the player takes it off or
replaces it themselves.

**Why this priority**: This is the feature.

**Independent Test**: With the window open and enough free slots in the other bags, Shift+right-click
an equipped bag's button. The bag ends up empty, every item is in another carried bag, and the
total count of each item is unchanged.

**Acceptance Scenarios**:

1. **Given** the window is open, the player is out of combat and the other bags have enough room,
   **When** the player Shift+right-clicks the button of an equipped bag, **Then** all of that bag's
   items move into the other carried bags and the bag stays equipped, empty.
2. **Given** a reagent bag with items is equipped and the other bags have enough room, **When** the
   player Shift+right-clicks the reagent bag slot's button, **Then** that bag is emptied the same way.
3. **Given** the Bagger window is closed, **When** the player Shift+right-clicks a bag button,
   **Then** Bagger moves nothing and shows no message.
4. **Given** the window is open, **When** the player Shift+right-clicks the backpack or the keyring
   button, **Then** Bagger moves nothing and shows no message.
5. **Given** the window is open, **When** the player clicks a bag button in any other way (left-click,
   plain right-click, Shift+left-click, dragging), **Then** the button does what it did before this
   feature.
6. **Given** a bag that is already empty, or a bag slot with no bag, **When** the player
   Shift+right-clicks its button, **Then** nothing moves and no message appears.

---

### User Story 2 - Emptying never leaves the bags in trouble (Priority: P1)

Something gets in the way: combat starts, the player moves an item, or loot arrives. Emptying
stops cleanly with a reason in chat. Every item is still in a bag, and the player can click again
to move the rest.

**Why this priority**: Losing or misplacing items is worse than not emptying the bag at all.

**Independent Test**: Start emptying a full bag and enter combat while it runs. Item counts match
those before the click, no item is on the cursor, and a message gives the reason.

**Acceptance Scenarios**:

1. **Given** the player is in combat with the window open, **When** they Shift+right-click a bag
   button, **Then** nothing moves and a message says a bag cannot be emptied in combat.
2. **Given** a bag is being emptied, **When** combat starts, **Then** emptying stops, a different
   message says it stopped because combat started, and it does not resume on its own.
3. **Given** a bag is being emptied, **When** the player moves an item or the bag contents change
   for another reason, **Then** emptying stops without overriding the change, and a message says why.
4. **Given** a bag is being emptied, **When** the player closes the Bagger window, **Then** emptying
   stops and a message says why.
5. **Given** emptying was interrupted, **When** the player Shift+right-clicks the same button again
   and nothing prevents it, **Then** the remaining items are moved (a click within a moment of the
   stop may need repeating, FR-014).
6. **Given** the bag holds items and a spell or item effect is waiting for a target item, **When** the
   player Shift+right-clicks the bag's button, **Then** nothing moves, the effect is not applied to
   any item by Bagger, and a message says why.

---

### User Story 3 - Move what fits and say what is left (Priority: P2)

The other bags do not have room for everything. Bagger moves what it can, and a chat message says
how many items stayed in the bag.

**Why this priority**: Nearly full bags are common when a player replaces a bag, but the feature
already helps players with enough room.

**Independent Test**: Leave fewer free slots in the other bags than the bag has items, with no
partial stacks to top up, and click. The free slots fill up, and the message's number equals the
number of slots still occupied in the bag.

**Acceptance Scenarios**:

1. **Given** a bag with 10 unstackable items and 6 suitable free slots elsewhere, **When** the player
   empties it, **Then** 6 items move, 4 stay, and a message says that 4 items stayed behind.
2. **Given** no item in the bag fits anywhere else, **When** the player empties it, **Then** nothing
   moves and the message gives the number of items that stayed.
3. **Given** every item fitted, **When** emptying ends, **Then** no message appears.

---

### User Story 4 - Items go where they belong (Priority: P2)

Moved items first join existing stacks, then go into a specialty bag made for them, and take
general space only when neither is possible.

**Why this priority**: It saves general space and lets more items fit; emptying works without it.

**Independent Test**: Put a partial stack, a reagent and an ordinary item in the bag, with a
matching partial stack and a free reagent bag slot elsewhere. After emptying, the stack was topped
up, the reagent is in the reagent bag, and the ordinary item is in an ordinary bag or the backpack.

**Acceptance Scenarios**:

1. **Given** the bag holds 5 of an item and another bag holds a partial stack with room for 5 or
   more, **When** the bag is emptied, **Then** the 5 join that stack and use no free slot.
2. **Given** the partial stack elsewhere has room for only part of the moved stack, **When** the bag
   is emptied, **Then** that stack is filled and the rest goes to a free slot by the same rules.
3. **Given** an item that a carried specialty bag accepts and a free slot in that bag, **When** the
   bag is emptied, **Then** the item goes there rather than to an ordinary bag.
4. **Given** the matching specialty bag is full, **When** the bag is emptied, **Then** the item goes to
   an ordinary bag or the backpack.
5. **Given** the bag being emptied is itself a specialty bag, **When** it is emptied, **Then** its items
   may go to ordinary bags or the backpack.
6. **Given** an item that needs a free slot in general space, and free slots in both the backpack and
   another ordinary bag, **When** the bag is emptied, **Then** the item goes to the other ordinary bag.
7. **Given** the only free slots left in general space are in the backpack, **When** the bag is
   emptied, **Then** the items go there, even if the backpack fills up.

---

### User Story 5 - The window stays steady during emptying (Priority: P2)

While a bag is being emptied, the player watches items leave their slots and appear in others. No
slot changes its place, so nothing looks like a sort. When the run ends, the window is laid out
once.

**Why this priority**: A window that is laid out again after every move is hard to follow and easy
to misclick, but the items move correctly without this.

**Independent Test**: Empty a bag with several items of different categories and watch the window,
once with "separate groups" off and once with it on. No slot changes its place until the run ends;
then the window is laid out once.

**Acceptance Scenarios**:

1. **Given** a bag is being emptied, **When** an item moves, **Then** its old slot shows as empty and
   its new slot shows the item, both in the places they already had in the window.
2. **Given** a bag is being emptied, **When** the run ends, whether finished, cancelled or stopped,
   **Then** the window is laid out once for the actual contents.
3. **Given** a run stops because combat started, **When** the game forbids rearranging the window in
   combat, **Then** the slots keep their places, still showing their actual contents, and the window
   is laid out when combat ends.
4. **Given** a bag is being emptied, **When** the player clicks or points at a slot, **Then** the click
   or tooltip applies to the item shown there.
5. **Given** a bag is being emptied, **When** the player clicks the "separate groups" button, **Then**
   the window may be laid out at once in the chosen mode, the run carries on, and the slots keep
   their new places until it ends.
6. **Given** the player is in combat with the window open and no bag was emptied, **When** loot arrives
   or an item is used up, **Then** the slot concerned and the free-slot count show it at once, no slot
   changes its place, and the window is laid out when combat ends.

---

### User Story 6 - The emptied bag's slots are shown last (Priority: P3)

The player has emptied a bag and wants to put it into a free slot. The first empty slots in the
window belong to other bags, so the player does not try to put the bag into itself.

**Why this priority**: It prevents a confusing refusal by the game, but the player can also find a
suitable slot without it.

**Independent Test**: Empty the first equipped bag with free slots left in a later ordinary bag. The
later bag's empty slots come before those of the emptied bag. Close and reopen the window: the empty
slots are in their usual order.

**Acceptance Scenarios**:

1. **Given** an emptying has left an ordinary bag completely empty and other ordinary bags have free
   slots, **When** the window is laid out at the end of the run, **Then** the emptied bag's slots come
   after all other empty slots of the ordinary bags.
2. **Given** an emptied bag's slots are shown last and the player is out of combat, **When** the window
   is closed and opened again, an item is put into that bag, or that bag is taken off or replaced,
   **Then** the empty slots are shown in their usual order.
3. **Given** an emptied bag's slots are shown last, **When** another emptying starts, **Then** that
   order ends, and the window shows it no longer once it is next laid out.
4. **Given** items stayed behind in the clicked bag, or the clicked bag is a specialty bag, **When** the
   run ends, **Then** the empty slots are shown in their usual order.

---

### Edge Cases

- The click itself opens the Bagger window: the window was closed when the player clicked, so
  nothing is emptied.
- An item is on the cursor at the click: Bagger moves nothing and says why, as the sort does.
- A spell or item effect starts waiting for a target item during a run: Bagger picks up no further
  item, and emptying stops with a message (FR-013).
- A bag is being emptied and the player Shift+right-clicks any equipped bag's button or clicks the
  sort button: emptying stops, and nothing new starts (FR-014).
- A sort is running and the player Shift+right-clicks an equipped bag's button: the sort stops, and
  no emptying starts (FR-014).
- Sorting or emptying is running and the player Shift+right-clicks a bag slot with no bag: nothing
  happens, and the run carries on.
- A slot stays locked: Bagger waits up to 3 seconds, then stops with a message.
- The game silently ignores a move: after 3 seconds both slots are unlocked and unchanged. The move
  counts as refused, and emptying carries on (FR-008).
- An item's details are not loaded yet: Bagger does not guess where it fits; it stops with a
  message and the player can try again.
- The game refuses to put an item into a specialty bag that should accept it: the item returns to
  its slot, that bag's free slots are not tried again for it in this run, and the next allowed place
  is used.
- The game refuses to top up a stack: that bag is not tried again for topping up that item in this
  run, but its free slots still are.
- Two stacks of one item cannot be combined (for example, one is bound and the other is not), and the
  game makes them trade places: nothing is lost, and the stack that came into the clicked bag goes on
  by the same rules. This happens at most once per item and bag in a run; a second click may do it
  again.
- Two partial stacks of one item are in the bag and one free slot remains elsewhere: the first
  stack takes the slot, and the second tops it up as far as it can.
- Only part of a stack fits: that part moves, and the rest counts as one item that stayed behind.
- A pinned item (the Hearthstone) is in the bag: it moves like any other item.
- The bag is taken off or swapped while being emptied: emptying stops with a message.
- A vendor, bank, mail or trade window is already open at the click: emptying works as usual, among
  carried bags only. If one opens or closes during the run, emptying stops with a message.
- The mouse rests on the bag's button during the run: the highlight of feature 007 keeps marking
  that bag's slots.
- A bag bar button is absent or hidden on this client: there is nothing to click and no error.
- Everything fits, but no free slot is left in the other ordinary bags or the backpack: the bag is
  empty, no message appears, and the player has to make room before taking it off, unless they
  replace it directly.
- During a run an item's new slot lies away from the item's category group, or an empty slot appears
  inside a group: both stay so until the window is laid out at the end of the run. The same holds for
  a pinned item (the Hearthstone), which is first again only then, and for the order inside a
  specialty bag's block.
- The game calls its own functions for closing or opening bags while it handles an emptying click: the
  window stays open (FR-005), so this neither stops the run nor ends the order of FR-026.
- A bag is put on, taken off or swapped during a run, so that the number of slots changes: the run
  stops as for any outside change (FR-013), and the new slots appear, or the old ones go, when the
  window is laid out at its end. If only the keyring grows, the run carries on and the new keyring
  slots appear at its end.
- Loot arrives right after a run: it is shown as usual. If it lands in the emptied bag, the empty slots
  return to their usual order; if it lands elsewhere, the emptied bag's slots stay last.
- The player picks up the emptied bag from the bag bar: its slots stay last while it is on the cursor,
  and also if it is put back. They go only when the bag is really taken off.
- A sort starts while an emptied bag's slots are shown last: that alone does not end the order. It ends
  when the sort puts an item into that bag.
- The window closes during a run: the run stops, and the next time the window opens it is laid out for
  the actual contents, with the empty slots in their usual order. In combat this waits as in FR-025.
- The emptied bag has the only empty slots of the ordinary bags: they are shown where the empty slots
  always are.
- The player Shift+right-clicks an already empty bag, or emptying cannot start: no emptying starts, so
  an emptied bag's slots that are shown last stay last.
- The run is stopped while its last move is still settling, and the bag turns out empty only
  afterwards: its slots are not shown last.
- The player hides the whole game interface (Alt+Z): this counts as closing the window.
- A bag is taken off, swapped or put back in combat, if the game allows it: the slots already shown
  show what is really there, or look empty if they are gone. New slots appear when combat ends.

## Requirements *(mandatory)*

### Functional Requirements

**Trigger**

- **FR-001**: While the Bagger window is open, Shift+right-clicking the button of one of the four
  equipped bag slots or of the reagent bag slot on the game's bag bar MUST start emptying the bag
  in that slot. Shift MUST be the only modifier key held.
- **FR-002**: If the window is closed at the moment of the click, Bagger MUST NOT move anything or
  show a message, even if the click opens the window.
- **FR-003**: The backpack and keyring buttons MUST NOT gain any new behaviour.
- **FR-004**: Emptying MUST start only from this click. No other event may start or resume it.
- **FR-005**: Every other click or drag on the bag bar, and the buttons' tooltips and highlight,
  MUST stay as they are. An emptying click MUST leave the window open, also when nothing moves.

**Moving items**

- **FR-006**: Emptying MUST move items only from the clicked bag into the player's other carried
  bags (the backpack included). It MUST NOT use the keyring or the bank as a destination, and MUST
  NOT rearrange items already in the other bags, other than topping up their stacks. The one
  exception is a top-up the game answers by making the two stacks trade places (FR-008).
- **FR-007**: Each item MUST go to the first of these places that has room and is not ruled out by
  FR-008:
  1. partial stacks of the same item in the other carried bags, including stacks placed there
     earlier in the same run;
  2. a free slot in another specialty bag that accepts the item (the reagent bag included);
  3. a free slot in another ordinary bag; the backpack's free slots come last, after those of
     every other ordinary bag.

  What is left of a stack after step 1 MUST continue with steps 2 and 3. Where several places of
  one step qualify, the first in bag order MUST be used, except that in step 3 the backpack is last.
  The backpack MAY fill up when there is no other room. The clicked bag's items MUST be taken in
  slot order, first slot first, so the same bags always give the same result.
- **FR-008**: An item MUST NOT be put into a bag that does not accept it. If the game refuses a
  move, the item MUST be back in its slot at once and the run MUST carry on, with these limits for
  the rest of the run:
  - a bag that refused to top up a stack of an item MUST NOT be tried again for topping up that item;
    its free slots MUST still be offered;
  - a bag that refused an item in a free slot MUST NOT be tried again for free slots for that item.

  Two results also count as a refusal: a move that after 3 seconds has left both slots unlocked and
  unchanged, and a top-up after which the two stacks have traded places. Traded stacks stay where
  they are, nothing may be lost, and the stack now in the clicked bag MUST continue by FR-007. Stacks
  may therefore trade places at most once per item and bag in a run. As every refusal rules out a
  place, a run MUST always end.
- **FR-009**: If not everything fits, Bagger MUST move every item, or part of a stack, that FR-007 and
  FR-008 leave a place for, and leave the rest in the bag.
- **FR-010**: Emptying MUST move one item at a time and MUST wait while an involved slot is locked,
  for at most 3 seconds. A slot still locked after that MUST stop the run (FR-013); it does not count
  as a refusal.
- **FR-011**: Emptying MUST NOT delete, sell, use, equip, mail, trade or bank any item, and MUST NOT
  take the bag off or replace it. It MUST NOT apply a waiting spell or item effect to any item.

**Stopping**

- **FR-012**: Emptying MUST NOT start in combat, with an item on the cursor, while a spell or item
  effect is waiting for a target item (an enchant, disenchanting, a sharpening stone and the like),
  while the details of an item it needs are not loaded, or when moving items is not available.
- **FR-013**: A running emptying MUST stop cleanly, and MUST NOT resume by itself, when:
  - combat starts;
  - the player picks up or moves an item;
  - a spell or item effect is waiting for a target item. Bagger MUST NOT pick up an item while one is
    waiting, so the run stops before its next move at the latest;
  - the contents of a carried bag change for any reason other than the run itself (loot, a quest
    reward, an item used up; the keyring does not count);
  - the clicked bag is removed or swapped;
  - the Bagger window closes;
  - a vendor, bank, mail or trade window opens or closes;
  - a slot stays locked beyond the limit of FR-010;
  - it cannot continue safely: details of an item it needs are missing, the game has not completed a
    move after 3 seconds and the move does not count as refused (FR-008), the run has taken more steps
    than it could need, or moving items is no longer available.
- **FR-014**: At most one run, a sort or an emptying, MUST be active at a time. While either is
  active, a click on the sort button or an emptying click on any button of FR-001 whose slot holds
  a bag MUST stop it cleanly and MUST NOT start another run. The next such click starts a new run
  as usual. Only a click within a moment of a stop, while the last move is still settling, may stop
  again with the "contents changed" message; the click after that works.
- **FR-015**: While a bag is being emptied, the sort button MUST look busy, as during a sort, and its
  tooltip MUST say that a bag is being emptied and that a click stops it.

**Messages**

- **FR-016**: When a run ends with items left because they did not fit or the game refused them, a
  chat message MUST say how many stayed behind. The number is the count of slots still occupied in
  the bag: a stack, or the rest of one, counts as one item.
- **FR-017**: When emptying cannot start for a reason in FR-012, or stops for a reason in FR-013, a
  short chat message MUST say why. Its wording MUST refer to emptying a bag, not to sorting. A click
  in combat and combat starting during a run MUST have different messages. Every message for a stop
  MUST also read correctly when some items have already moved. A removed or swapped bag MAY be
  reported as the player having moved an item or as the bag contents having changed.
- **FR-018**: No message MUST appear when the bag was emptied completely, was already empty, the
  slot holds no bag, or the player stopped the run by a click (FR-014). An empty bag or bag slot
  gives no message for any reason in FR-012 either.
- **FR-019**: All new texts MUST be available in Russian and English, following the client language.
  Behaviour MUST be identical in both and MUST NOT depend on item or bag names.

**Safety and verification**

- **FR-020**: The feature MUST NOT cause an "action blocked" message or a script error, in or out of
  combat, and MUST NOT disturb the game's own bag buttons.
- **FR-021**: The window MUST keep showing the actual contents of every slot during and after
  emptying, in both display modes. During a run it does so without moving any slot (FR-024).
- **FR-022**: Before implementation starts, the player MUST confirm in the game that
  Shift+right-click on these buttons can be noticed by Bagger, and what the game itself does on that
  click, in particular whether it opens or closes bags. If FR-001 or FR-005 cannot be met safely,
  the trigger goes back to the player for a decision.
- **FR-023**: User documentation that says Bagger moves items only from the sort button MUST be
  updated to include this click and describe the gesture.

**Display**

- **FR-024**: From the start to the end of a run, every slot MUST keep its place in the window, in
  both display modes. The contents shown in each slot (icon, count, colours, or the look of an empty
  slot), and the free-slot count, MUST still be updated in place after every move, so that the
  window never shows an item that is not there and a click always acts on what the player sees. The
  one exception is a layout the player asks for with the "separate groups" button: it MAY happen at
  once (otherwise the chosen mode shows at the end of the run), MUST NOT stop the run, and the slots
  then keep their new places.
- **FR-025**: When a run ends, for whatever reason, the window MUST be laid out once for the actual
  contents. If the game forbids rearranging in combat, this MUST happen when combat ends (001
  FR-014a). If the run ended because the window closed, it MUST be done by the time the window opens
  again. Changes after the end of the run, including a last move that settles only then, are shown as
  usual. A click after which no item can be moved, or that cannot start, changes nothing in the window
  and needs no layout.
- **FR-026**: When a run ends, for any reason but the window closing, with the clicked bag
  completely empty and that bag is an ordinary bag, its slots MUST be shown, in slot order, after
  all other empty slots of the ordinary bags (the backpack included), in both display modes, from
  the layout of FR-025 on. This lasts until the first of these:
  - the Bagger window closes;
  - the bag holds an item again;
  - the bag is taken off, moved to another bag slot or replaced, except as in Assumptions;
  - another emptying starts. The slots still keep their places during that run (FR-024).

  After that the empty slots MUST return to their usual order the next time the window is laid out. After
  the window was closed, that MUST be by the time it opens again, or when combat ends if the game
  forbids rearranging in combat.
  Only the order of the ordinary bags' empty slots changes: the order of items, the free-slot count
  and the specialty-bag and keyring blocks MUST stay as they are. Nothing about it may be saved
  between sessions.
- **FR-027**: While the game forbids rearranging in combat, the window MUST still show the actual
  contents of every slot it already shows, and the free-slot count, whenever the bags change, whether
  or not a bag was emptied. No slot changes its place until combat ends. This MUST NOT cause an
  "action blocked" message or visible stutter.

### Key Entities

- **Emptying click**: A Shift+right-click on a button of FR-001, with Shift as the only modifier key
  and the Bagger window open. It is an emptying click whether or not anything moves (in combat, on an
  empty bag, on a slot with no bag).
- **Clicked bag**: The bag in the slot whose button was Shift+right-clicked; the only source of
  moved items.
- **Destination bag**: Any other carried bag. It is either a **specialty bag**, which accepts only
  certain items (the reagent bag included), or an **ordinary bag**, which accepts any item. The
  backpack counts as ordinary for destinations, but its free slots are used last (FR-007); the
  keyring is never a destination.
- **Partial stack**: A stack of an item that has room for more of it.
- **Emptying run**: The work started by one click. It ends as finished (nothing left that FR-007 and
  FR-008 leave a place for), cancelled by the player, or stopped with a reason.
- **Item that stayed behind**: One slot still occupied in the clicked bag when a run finishes.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With enough room elsewhere, one click leaves the bag with 0 items. If a free slot is
  then left in the backpack or another ordinary bag, the player can take the bag off without moving
  any item by hand.
- **SC-002**: In 100% of finished, cancelled or interrupted runs, the total count of every item is
  the same before and after, apart from what an outside change (such as loot) added or removed, and
  Bagger leaves no item on the cursor.
- **SC-003**: When not everything fits, the number in the message equals the number of occupied
  slots in the bag in 100% of runs, and a second click right afterwards moves 0 items. The second
  part does not apply when the game refused a move or made two stacks trade places: a new click may
  try those again.
- **SC-004**: In a run without refused moves, a full bag is emptied within 15 seconds, as the
  slowest of 3 runs under the player's usual connection, with no visible stutter.
- **SC-005**: With the window closed, 10 Shift+right-clicks on bag buttons move 0 items and produce
  0 Bagger messages.
- **SC-006**: Using the feature in and out of combat produces 0 "action blocked" messages and 0
  script errors.
- **SC-007**: The same bags give the same result on a Russian and an English client.
- **SC-008**: During a run in which the player does not click the "separate groups" button, 0 slots
  change their place in the window, in both display modes, and the end of the run causes exactly 1
  new layout. Layouts for changes after the end of the run (FR-025) do not count. A click after which
  no item can be moved, or that cannot start, needs no layout.
- **SC-009**: In a run without refused moves, Bagger puts an item into a free slot of the backpack only
  when no other ordinary bag, the clicked bag aside, has a free slot left.
- **SC-010**: If an ordinary bag is completely empty at the end of the run that emptied it, then from
  the layout at the end of that run until a condition of FR-026 ends the order, 0 of that bag's slots
  are shown before an empty slot of another ordinary bag or the backpack.
- **SC-011**: While the game forbids rearranging in combat, with the window open, 100% of bag changes
  show at once in the slots already shown and in the free-slot count, 0 slots change their place
  before combat ends, and there are 0 "action blocked" messages and no visible stutter.

## Assumptions

- Either Shift key works. Shift together with Ctrl or Alt is a different gesture and is ignored.
- The feature adds no setting, button or slash command, and no hint to the bag buttons' tooltips
  (007 FR-016). Players learn of it from the user documentation.
- Unlike the sort (003 FR-005a), emptying may move items out of a specialty bag, because the player
  asked for that bag to be emptied.
- This feature narrows 007 FR-016 and SC-007, which keep every click on the bag buttons unchanged:
  Shift+right-click on the five buttons of FR-001 is now the exception.
- It also extends 003 FR-013: an emptying click stops a running sort, as the sort button does.
- An outside change that leaves exactly the contents the run expected (for example, one item looted
  and one of the same used up at the same moment) cannot be noticed. It is harmless, because each move
  is planned from the actual contents.
- Windows other than vendor, bank, mail and trade (the auction house, for example) do not stop a run.
- A spell waiting for a target other than an item may block or stop emptying in the same way.
- The sort's own rules for starting and stopping do not change, and neither does the way the window
  is shown during a sort. The only difference a sort can show is the order of the empty slots while
  FR-026 applies.
- FR-024 makes an exception to 001 FR-014a and 006 FR-014, under which the window is laid out again
  whenever contents change: during a run this waits for its end. With FR-027 the window behaves
  this way in combat too.
- FR-026 makes an exception to the usual order of the ordinary bags' empty slots, which is bag order.
- If the emptied bag is replaced by, or trades places with, another empty ordinary bag with the same
  number of slots, Bagger may not notice, and that bag's slots may stay last until another condition
  of FR-026 ends it. This is harmless.
- Emptying does not sort. Items take the first suitable place, and the player can sort afterwards.
- Bagger does not make extra room by merging stacks that lie in the other bags.
- Which items a specialty bag accepts is what the game itself allows for that bag.
- The game lets several items be moved one after another from a single click, as the sort already
  relies on.
- The game cannot be run in the development environment, so the player confirms in-game behaviour
  with this feature's checklist.
- Out of scope: emptying the backpack or keyring, moving items to the bank, emptying bank bags,
  taking the bag off or replacing it automatically, undo, keeping a slot free for the bag that is
  taken off, and any change to how the window is shown during a sort.
