# Research: Empty a Bag with Shift+Right-Click

Spec: [spec.md](./spec.md). Contracts: [contracts/empty-bag.md](./contracts/empty-bag.md). Data
shapes: [data-model.md](./data-model.md). Validation: [quickstart.md](./quickstart.md).

Statements about the client are marked **VERIFIED** (with the spec that recorded it) or
**UNVERIFIED** (gate in quickstart §3, or a checklist row in §4).

## What is already known

- The five buttons are `CharacterBag0Slot`..`CharacterBag3Slot` (bags 1-4) and
  `CharacterReagentBag0Slot` (bag 5). They exist, are visible and are **not protected**.
  **VERIFIED** (007 G1). `HookScript` works on them (007 G2b).
- `C_Container.PickupContainerItem` can be called several times after one click, also from a timer,
  and a pair leaves the cursor empty. **VERIFIED** (003 G1, G2). `ClearCursor` puts a picked-up
  item back (003 G8). Dropping onto a partial stack fills it and returns the rest (003 G6).
- All nine game functions Bagger hooks for opening bags exist, `ToggleKeyRing` does not.
  **VERIFIED** (003 S19).
- The reagent bag reports family 0 and takes items by the client's reagent flag (003 R10).
- `UI/Frame.lua`'s `onHook` turns a game call such as `ToggleBag` or `ToggleAllBags` into a toggle
  of the Bagger window. Hiding the window calls `Sorter.Stop("WINDOW")`, which prints a message.
- On Shift+right-click the five buttons run `PreClick` and `OnClick`, and between them the game
  calls its bag functions in the same tick. **VERIFIED** (G1, § Gate results; bag 1 and the reagent
  bag were clicked).

## R1 - Noticing the click (FR-001 to FR-005, FR-022)

- **Decision**: `button:HookScript("PreClick", handler)` on the five buttons, installed by
  `UI/BagBar.lua` next to the hover hooks. The handler acts only when the mouse button is
  `"RightButton"`, Shift is the only modifier (`ns.Compat.OnlyShiftDown()`) and `BaggerFrame` is
  shown. It then holds the window (R2) and calls `ns.Sorter.Empty(bag)`. All the work happens
  there; there is no second hook on `OnClick`.
- **Why PreClick**: it runs before the button's `OnClick`, so everything is read before the game
  acts, without storing any state between two handlers:
  - *window*: a click that opens the window finds it closed (FR-002); a click that would close it
    finds it open;
  - *cursor*: the game may put a held item into the clicked bag on a click. After `OnClick` the
    cursor would look free and Bagger would start on a bag that is just receiving an item. Before
    it, the item is still on the cursor and FR-012 applies;
  - *running run*: it is stopped before the game can disturb it (FR-014).
- **Taint**: the buttons are not protected, `PreClick` is separate from `OnClick`, and
  `HookScript` leaves Blizzard's own handlers in place. No Blizzard function is replaced and no
  property of the button changes.
- **Gate G1**: `PreClick` fires once for this click, before the game's bag calls and `OnClick`.
  **VERIFIED** (§ Gate results).
- **Fallback if no `PreClick`/`OnClick` fires for the right button** (button not registered for
  right clicks): the same handler on `OnMouseUp`, acting only when the button is still under the
  mouse. In that case the game's click handler does not run either, so nothing needs to be sampled
  earlier. Allowed only if G1 shows no `game` line for the click.
- **Alternatives considered**:
  - *`RegisterForClicks("AnyUp")` on the game's button*: rejected. It replaces the button's click
    registration; it would make the game's `OnClick` run for clicks it never received before (plain
    right-click could start toggling bags, against FR-005), and there is no getter to restore the
    old value. It is not used even as a fallback; if both routes above fail, the trigger goes back
    to the player.
  - *`OnClick` post-hook alone*: rejected, it sees the window and cursor after the game acted.
  - *`PreClick` to sample plus `OnClick` to act*: works, but needs stored state and still has to
    distinguish what the game did in between. One hook is smaller.
  - *`OnMouseDown`*: fires on the press, also when the player drags off the button, and earlier than
    the game's handler by an unknown number of frames, so the hold of R2 would need a duration.
  - *`SetScript`, or an overlay button on top*: forbidden (Principle II) or breaks FR-005.
  - *A secure modified-click attribute*: these are not secure action buttons, and moving items does
    not need one.

## R2 - Keeping the window open (FR-005, FR-018)

- **Problem**: on many clients a Shift-click on a bag button toggles all bags. Bagger's own hook
  would then close the window, stop the run just started and print "window closed".
- **Decision**: `UI.HoldWindow()` tells the hook decider to keep the window as it is for the current
  `GetTime()` tick (`decider:Hold(now)`). While held, `decider:Apply` returns the current visibility
  and leaves its own state (`openedByGame`, tick) untouched. `onHook` still hides the default bag
  frames, so none shows up. `GetTime()` is constant within a frame, and the decider already relies on
  that to group nested calls, so the hold ends by itself and cannot get stuck.
- **When it holds**: on every Shift+right-click on the five buttons with the window open, also when
  nothing is emptied (combat, empty bag, empty slot), so the same gesture never closes the window in
  one case and not in another. A click with the window closed holds nothing: the game opens the bags
  as today.
- **Where**: in the pure decider (`Logic/Hooks.lua`), so it is covered by `hooks_spec.lua`.
- **Depends on G1**: the game's calls must come in the same tick as `PreClick`. They do
  (**VERIFIED**, § Gate results), so the hold lasts for the current tick.
- **Alternatives considered**: reopening the window after the game closed it (rejected: the run is
  already stopped, and the window flickers); ignoring `OnHide` during a run (rejected: closing the
  window must stop the run); a flag cleared in `OnClick` (rejected: stays set if `OnClick` does not
  run).

## R3 - Reusing the sort's run (coordinator point 2)

- **Decision**: one run state machine (`ns.Sort.NewRun`) and one driver (`Sorter.lua`), with an
  optional **job** passed to `run:Start(slots, env, job)`. Without a job the run is the sort and
  takes the same branches as today. The emptying job comes from the new pure `Logic/Empty.lua`.

  | Shared, unchanged | Differs through the job |
  |---|---|
  | the sort's start checks and their order; waiting for flush and unlock; content record; `CHANGED` for slots outside the move; `PLAYER` on a foreign lock; step limit; token | planner (`NextMoves`); step limit factor; the check for a waiting spell (R9) |
  | pickup pair, cursor check, `ClearCursor`; 3 s watchdog timer; stop events; `OnBagsSettled`/`OnLockChanged` | which refused moves are remembered (`RefusedKey`): all, not only those into specialty bags (FR-008) |
  | one `run` object, so a second run cannot exist (FR-014); a start while active cancels silently | how a settled move is judged (`Outcome`, R5); what the watchdog does with an unchanged move (R6); message prefix and the "stayed behind" message |

- **Rationale**: the shared part is what protects items, was verified in game by 003, and gives
  FR-014 with no extra code. The change to `Logic/Sort.lua` and `Sorter.lua` is small.
- **Regression proof**: `sort_spec.lua` and `sorter_spec.lua` must pass **with no existing case
  edited** (cases are only added). *This held for T001 to T009. The amendment changes four
  `sorter_spec.lua` cases of the block "emptying", because of the new destination order (R10); the
  cases about the sort still may not change.* A throwaway prototype outside the repository (planner, run and
  `Sorter.lua` with stubs for the game; not the click hook or the window hold) passed all 759
  existing specs unmodified. Results of its simulation on 2026-12-24, with the rules of R4 to R6 and
  R9:

  | Runs | Set-up | Ended as |
  |---|---|---|
  | 4000 | some moves refused (at once or silently), some stacks trade places | 3816 emptied or already empty, 184 with items left |
  | 2000 | every move refused | 1831 with items left, 169 had an empty bag |
  | 4000 | as the first, and a spell starts waiting at a random moment | 1837 stopped with `SPELL`, 2111 emptied or already empty, 52 with items left |

  In all of them item totals were unchanged, the cursor was empty, no item was picked up while a spell
  was waiting, no refused top-up or free slot was tried again (only full stacks traded more than once,
  R5), the number in the message matched, and
  a finished run left nothing that still had a place. No run reached the step limit; the largest had
  1.15 moves per sortable slot. In a separate worst case (36 different items, all refused twice by
  each of 5 bags) 360 moves were needed, with a limit of 2652.
- **Alternatives considered**:
  - *A separate state machine and driver*: leaves the sort's files alone, but copies the most
    delicate 150 lines, needs a cross-check for FR-014 in both drivers, and any later fix twice.
  - *Emptying as an option inside `Sort.NextMoves`*: rejected; the sort's planner works on regions
    and never leaves a specialty bag, emptying needs neither.

## R4 - Planner (FR-006 to FR-009, FR-012)

- **Decision**: `ns.Empty.NextMoves` is stateless like the sort's planner: each move is planned from
  the current scan. It walks the clicked bag's occupied slots in slot order and returns the first one
  that has a destination, one move at a time (`ns.Sort.BATCH` is not used). Destination order:
  1. a partial stack of the same item; 2. a free slot in a specialty bag that accepts it; 3. a free
  slot in an ordinary bag. Within a step, the first in bag order; since the amendment of 2026-12-24
  the backpack is last in step 3 (R10).
- **Refusals are kept per item, bag and kind of move** (FR-008): `merge` (top-up) or `free` (free
  slot). A bag that refused a top-up is skipped in step 1 only and still offers its free slots; a bag
  that refused a free slot is skipped in steps 2 and 3 only and may still be topped up.
- The rest of a stack stays the first source, so it goes on by the same rules (US4-2). Stacks placed
  earlier in the run are ordinary partial stacks in the next scan (FR-007 step 1).
- **What a bag accepts**: reagent bag: `facts.isReagent`; other specialty bags:
  `ns.Sort.Accepts(family, itemFamily)`. Same rules as 003 R10.
- **Loaded details**: every occupied slot of the clicked bag needs `itemID` and `maxStack`.
  `itemFamily` is needed too when another carried bag has a family other than 0; otherwise it
  decides nothing and is not asked for. When the client has no item-family function at all
  (`ns.Compat.HasItemFamily` false), a missing family means "no specialty bag", as in the sort.
  Items in the other bags need no details: a partial stack is recognised by item ID and count, with
  the maximum taken from the moved item.
- **Step limit**: 12 x the sortable slots. With S slots in the clicked bag, N in the others and 5
  other carried bags, every issued move does one of these:
  - it is refused: at most 2 x 5 = 10 times per item (once per bag and kind), and the bag holds at
    most S different items; a trade brings in no new item ID. At most 10 S;
  - it empties its source slot, which nothing refills: at most S;
  - it fills a stack in another bag, which stays full: at most N.

  Together at most 11 S + N, which is always below 12 (S + N). No legitimate run is cut off, and every
  run ends (FR-008).

## R5 - Loot in a slot of the current move, traded stacks (FR-008, FR-013)

- **Problem**: the sort only asks whether a slot of the move changed. Loot landing in the vacated
  source slot, or joining the destination stack, passes as the run's own change.
- **Decision**: the emptying move records what both slots held and what they must hold afterwards.
  When the move has settled and is unlocked, `ns.Empty.Outcome(slots, move)` compares:

  | Outcome | Source / destination now | Run |
  |---|---|---|
  | `done` | both as expected | plans the next move |
  | `unchanged` | both as before | waits; the watchdog decides (R6) |
  | `partial` | one as expected, one as before | waits: the scan is not complete yet |
  | `refused` | the two stacks traded places | a refused top-up (FR-008): remembered as `merge` for that item and bag, the run goes on |
  | `changed` | anything else | stops with `CHANGED` |

  So the extra item is noticed in both cases. The exception is an outside change that leaves exactly
  the expected contents (spec § Assumptions). It cannot be told apart and does no harm: the next move
  is planned from the real contents.
- **Why wait on `partial`**: a lock event re-reads one slot, so for a moment one record can be newer
  than the other. Stopping then would be a false alarm; the wait is bounded by the watchdog.
- **Traded stacks** stay where they are. The stack now in the clicked bag is the first source again
  and continues by FR-007, without another top-up into that bag; that bag's free slots are still
  offered. Two cases look different from a plain trade:
  - *equal counts*: nothing seems to have changed. The watchdog counts it as a refused top-up (R6);
  - *the moved stack was full*: a trade leaves the same counts as a completed top-up (20 onto 5 gives
    5 and 20 either way), so it is taken for `done`. If that bag holds another partial stack of the
    item, one more trade is possible there. Item IDs and counts cannot show the difference; no item
    is lost and the run still ends, because each such move leaves a full stack behind (R4).
- **Tests**: `empty_spec.lua` covers each row, including loot in the vacated slot, loot on the
  destination stack, the harmless exception and the two special trades. `sorter_spec.lua` runs the
  loot cases through the driver. In game only checklist row 17 (loot at some point during the run) is
  practical.
- **The sort is not changed** here: its looser check is 003's accepted behaviour.

## R6 - A refused move (FR-008, FR-010)

- **Refused at once**: the item is still on the cursor after the pair. The driver puts it back with
  `ClearCursor` in the same call (003 R13) and `run:OnRefused` remembers item, bag and kind. For
  emptying this applies to every bag, so the run carries on (the sort stops unless the bag is a
  specialty bag).
- **Refused by the server**: the cursor is empty, but the slots unlock unchanged, perhaps with no bag
  update at all. This is **UNVERIFIED** (003 S4 did not settle which form the reagent bag uses). The
  3-second watchdog therefore calls `run:OnTimeout`: if both slots are unlocked and unchanged, the
  move counts as refused and the run goes on. In every other case, a slot that is still locked
  included, it stops with `TIMEOUT` (FR-010). For the sort `OnTimeout` always gives `TIMEOUT`, as
  today.
- Such a refusal costs 3 seconds, at most twice per item and bag. It should be rare, because the
  planner only offers a bag that should accept the item. SC-004 does not cover runs with refusals.
- **Alternative considered**: treating "settled, unlocked, unchanged" as refused straight away.
  Rejected: an unrelated bag update can produce that state just before the move's own update.

## R7 - Stops, messages and the button (FR-012 to FR-018)

- `Sorter.Empty(bag)` looks at the clicked bag first. A slot with no bag does nothing, even while a
  run is active. With a run active it cancels silently. An empty bag does nothing and is silent,
  whatever FR-012 would say (FR-018). Only then come the start checks.
- **Bag removed or swapped** needs no reason of its own (FR-017 allows it): picking the bag up raises
  a lock event without a bag slot (`PLAYER`), and other slots or contents give `CHANGED`.
  **UNVERIFIED** for this client, checklist row 18.
- When the run ends as finished, the driver counts the occupied slots of the clicked bag and prints
  `EMPTY_LEFT` if any are left. This includes items the game refused everywhere (FR-016).
- The number comes after a colon in both languages, so no plural forms are needed.
- **Wording** (FR-017): `COMBAT`, `CURSOR`, `SPELL`, `NOT_READY` and `UNAVAILABLE` can end a click before
  the first move or a run part-way. Their texts say that the bag could not (or cannot) be emptied and
  why, which is true in both cases; none says "was not emptied". All other reasons only occur during a
  run and say "stopped".
- `STUCK` means only the step limit for an emptying, so its text says that, not "could not be moved".
- The sort button already looks busy while `Sorter.IsActive()`; only its tooltip asks
  `Sorter.IsEmptying()`.
- **Click right after a stop** (FR-014): it can meet the last move still settling and stop with
  "contents changed"; the click after that works. The sort does the same.

## R8 - Performance (Principle IV, SC-004)

*(Amended: the window no longer lays itself out after every move, see R11; that is less work, not more.)*

One pass over at most ~150 slot records per event while a run is active, nothing while idle, no new
event, `OnUpdate` or frame. One extra script hook per button. One move per round trip empties a bag
of up to 36 slots; the sort moved full bags within its 15-second target at the same pace (003 S12,
without measured times). Checklist row 21 measures it.

## R9 - A spell or item effect waiting for a target (FR-011 to FR-013, US2-6)

- **Problem**: while an enchant, disenchanting or a sharpening stone waits for its target, picking up
  an item can apply the effect to that item (assumed, not tested on purpose). Disenchanting would
  destroy it.
- **Decision**: `ns.Compat.SpellWaiting()` asks `SpellIsTargeting()`; if that function is missing,
  `SpellCanTargetItem()`; if both are missing it returns nil. Both functions exist (**VERIFIED**,
  gate G2, § Gate results). A waiting effect is reported at `PreClick`: click b, first postponed, was
  reported as passed by the player (§ Checklist results).
  `SpellIsTargeting` is preferred because it also covers effects with other targets, which the spec
  allows to block as well (§ Assumptions).
- **A missing function means "cannot tell", and then emptying is unavailable** (`UNAVAILABLE`, nothing
  moves). Taking it for "nothing is waiting" would risk an irreplaceable item for a convenience
  (Principle III).
- **When it is asked**:
  - at the start, after the checks shared with the sort: `SPELL`;
  - during a run, whenever the planner returns a move, `LOCKED` or `NOT_READY`: before a
    move is issued or a locked slot is waited for, and `SPELL` wins over `NOT_READY`. Planning
    and pickup happen in the same call, so no effect can appear in between. If nothing is left to
    move, the run ends as finished, so a completely emptied bag gives no message (FR-018).

  No event is needed: FR-013 asks for a stop before the next move at the latest. If using the item
  also locks its slot, the run stops with `PLAYER` instead, which is equally true.
- **The sort is unchanged** (spec § Assumptions). `Sorter.lua` puts `spellWaiting` into `env` only for
  an emptying, and the run looks at it only when it has a job. The existing `sorter_spec.lua` case that
  compares the sort's whole `env` stays as it is and proves this.
- **The click itself**: a right-click may cancel a waiting effect. Whether that happens before or after
  `PreClick` was unknown when this was written; click b has since given the first of the results below. G2 prints the state on press, at `PreClick` and
  on release. If the effect is
  still waiting at `PreClick`, the design works as planned. If it is there on press but gone at
  `PreClick`, the handler also remembers the state from `OnMouseDown`. If it is gone on press already,
  no addon can see it: nothing can be applied to an item, but the bag would be emptied without the
  message US2-6 asks for. That result goes back to the player before anything is built.
- **Alternatives considered**: cancelling the effect for the player (rejected: it is the player's
  action); stopping on a spell-cast event (rejected: one more unverified event, no added safety);
  adding the check to the sort (excluded by the spec; the sort has the same exposure, see plan § Risks).

## Amendment of 2026-12-24 (R10 to R14)

Designed against the merged code of T001 to T009 (`2f2f287`). A second throwaway prototype outside the
repository applied these decisions to a copy of the code. `luacheck` found nothing in the changed files, all 904 existing cases
passed except the seven listed in R10, and nine added cases ran the real `Inventory.lua`,
`Sorter.lua` and `UI/Frame.lua` against a stub client. Where a decision below says "prototype", it
was observed there. Nothing of the amendment is verified in game.

## R10 - The backpack's free slots come last (FR-007, SC-009)

- **Decision**: in step 3 `ns.Empty.NextMoves` remembers the first free slot of the backpack (bag 0)
  apart from the first one of the other ordinary bags, and uses it only when there is no other.
  Steps 1 and 2 stay in bag order. The step limit of R4 does not depend on the order and stays.
- **Alternative**: passing the slots in another order. Rejected: it would also change which stack is
  topped up first, and the run compares slots by their place in the list.
- **Existing cases that must change**, only in their expected destination (found with the prototype):
  - `empty_spec.lua`, `Empty.NextMoves`: "takes the first destination in bag order within each step";
    "keeps a bag's free slots open after a refused top-up"; "asks for the item family only when another
    carried bag needs it";
  - `sorter_spec.lua`, block "emptying": "moves the bag's items out one move at a time and ends
    silently"; "refused at once is put back and the run goes on elsewhere"; "refused without a word is
    dropped by the watchdog and the run goes on"; "with the item's slot still locked waits under a
    watchdog of its own".

  No case about the sort is among them, and `sort_spec.lua` does not change.

## R11 - Slots keep their place during an emptying (FR-021, FR-024, FR-027)

- **What the code does today** (read, not assumed):
  - Every layout goes through `UI:Refresh` -> `layoutAll`; nothing else places a slot, sizes the window
    or changes the legend.
  - Outside combat three paths ask for one: `Inventory.Flush`, an `ITEM_LOCK_CHANGED` that changes a
    category, and late item data (`OnItemInfo`). `SetSeparateGroups` calls `UI:Refresh` itself.
  - A pooled button is bound to one (bag, slot) and only `layoutAll` rebinds it. Updating it in place
    therefore keeps clicks and tooltips on the item that is shown (US5-4).
- **Decision**: one condition in `UI:Refresh`: in combat **or while `ns.Sorter.IsEmptying()`** it
  updates every placed slot and the free-slot count in place, sets `UI.layoutPending` and does no layout. This
  covers all paths above, because out of combat they all end there. A sort is not an emptying, so its
  display does not change.
- **The "separate groups" button waits too**: FR-024 allows a layout at once or at the end. Waiting needs
  no code, is what the button already does in combat, and leaves exactly one layout per run. The button
  itself shows the new state at once.
- **In combat the buttons are not updated on every path.** `Inventory.requestRefresh` holds the request
  back without calling the UI, so after `Inventory.Flush` in combat neither the buttons nor the free-slot
  count change until combat ends. Only slots named by a lock event or by late item data are redrawn. For
  this feature it matters when combat stops a run while the last move is still settling (US5-3). It
  is an older gap that affects loot in combat as well. FR-027 (SC-011) requires it closed for every bag
  change in combat, with or without an emptying.
  **Decision**: in combat `Flush` also calls the new `UI:RefreshContents()`, which updates every placed slot
  (rule below) and the count (textures and text only, as the lock path already does in combat). It is called in `Flush`
  and not in `requestRefresh`, because the other two callers redraw their slots already. No slot changes its place; the
  held layout follows when combat ends. Covered by the `steady_window_spec.lua` case
  "a flush in combat without an emptying updates every slot and the free-slot count in place"
  (quickstart §1) and in game by row 43.
  Prototype: without it the vacated slot still showed the item.
- **`RefreshContents` goes by the placed slots, not by the records.** `ScanBag` drops the records of a bag
  that is taken off or smaller, and makes new ones, without a `button`, when a bag is put back. Going by
  `rec.button` would leave the old picture in both cases, while a click acts on what is really there.
  **Decision**: for every (bag, slot) in `placed`, take the bound button with `ItemButtons.Acquire(bag,
  slot)`; with a record, set `rec.button` to it and call `ItemButtons.Update(button, rec)`; without one,
  call `Update` with a reused record that has only `bag` and `slot`, which draws an empty slot. Setting
  `rec.button` also lets the lock and item-data paths reach the slot again. Checked in the code:
  - *`Acquire` cannot return nil or bind anew here*: `layoutAll` adds a slot to `placed` only with the
    button it has just bound, and unbinds and removes both together, never in combat. `Acquire` returns a
    bound button before it looks at combat. So nothing is created, moved, shown or re-parented.
  - *Look*: icon, count, quality, brackets and dimming go; background and border stay.
    `ItemButtons.Clear` gives the same look but leaves a running cooldown on the slot, so it is not used.
    `Update` asks for the cooldown of a slot that is gone; `ns.Compat.GetCooldown` turns no answer into 0
    (that the client gives no error for it is **UNVERIFIED**, rows 18 and 43).
  - *Clicks*: the button keeps its (bag, slot) and the game's own handler, which finds no item there.
    With an item on the cursor the game decides, as for every slot (**UNVERIFIED**, row 43).
  - *Keyring*: its slots are in `placed` and in `Inventory.slots` like all others.
  - *During an emptying outside combat* the same rule applies through `UI:Refresh`.

  Prototype with the real `UI/ItemButtons.lua`: a bag taken off in combat, then none, a smaller, an equal or
  a larger one put on. All correct with this rule; the old item stayed visible with the earlier one.
- **Slots without a button** (the keyring grows, a bag is put on or is larger than before) are not in
  `placed` and appear at the next layout: at the end of the run, or when combat ends. When a bag is taken off, the run stops in the same `Flush`, unless a slot of the
  current move is still locked; it then stops at the unlock or by the watchdog.
- **Alternatives considered**: holding requests in `Inventory` (rejected: three places instead of one,
  and `SetSeparateGroups` would go past it); remembering the order of the slots and laying out in that
  order (rejected: more state for the same picture).

## R12 - Exactly one layout at the end of a run (FR-025, SC-008)

- **Problem**: `Flush` asks for its refresh before it calls `Sorter.OnBagsSettled`. When that call ends
  the run, the refresh was already held back, so the end has to ask for the layout itself.
- **Every end passes `handle` in `Sorter.lua`**: finished, stopped with a reason, cancelled by either
  button, watchdog, refused drop. All return a `done` or `stop` action to it. A refused start does too,
  so the action alone does not say whether a run took place.
- **Decision**: `Sorter.Empty` looks at `run:IsActive()` right after `run:Start`. If it is true, a run
  has begun (`begun = true`). `handle` calls `finish(reason)` on `done` or `stop` only when `begun` is
  set. `finish` clears it, decides the order of R13 and calls `UI:Refresh()` once. The run is idle by
  then, so the refresh is not held back.
- **A start that ends in the same call without a move** (a refused start, or nothing has a place) never
  held the window and changed nothing: no layout (FR-025 and SC-008 ask for none after such a click), and
  an order that applies stays. While an order
  applies, "nothing has a place" cannot occur, because the emptied bag itself has room.
- **A run stopped by combat**: at `PLAYER_REGEN_DISABLED` the lockdown may not be active yet
  (**UNVERIFIED** here). `UI:Refresh` asks `InCombatLockdown()`, so the layout happens at once or when
  combat ends. FR-025 allows both.
- **Two pending flags**: `Inventory.layoutPending` and `UI.layoutPending` are each served by their own
  `PLAYER_REGEN_ENABLED` handler. If a run ends under lockdown and its last move settles afterwards,
  both are set. With the window's handler first, which is the order they are registered in, the prototype
  laid out twice. **Decision**: after a layout `UI:Refresh` calls `ns.Inventory.OnLaidOut()`, which
  clears Inventory's flag and held set: a full layout answers every waiting request. One layout, in
  either handler order.
- **Window closed**: see R13. The layout happens while the window is hidden, as every refresh of a hidden
  window does today, so `UI:Show` still needs none.
- **The emptying click does not close the window**: gate G1 has all of the game's bag calls in the tick
  of `PreClick`; with the hold (R2) `decider:Apply` returns the current visibility and `onHook` then does
  not call `setVisible`, so `OnHide` does not fire. The emptying the player reported as passed agrees:
  an `OnHide` would have stopped it with the "window was closed" message.
- **Alternatives considered**: calling `OnBagsSettled` before the refresh in `Flush` (rejected: it
  changes the order for the sort, and an `inventory_spec.lua` case fixes it; ends outside a flush would
  still need their own call); a callback from the run in `Logic/Sort.lua` (rejected: `handle` already
  sees every end).

## R13 - The emptied bag's slots last (FR-026, SC-010)

- **Decision, order**: `ns.Layout.Group(slots, lastBag)` puts the ordinary empty slots of `lastBag` at
  the end of the `EMPTY` section, in slot order. Both display modes use the same sections. Without
  `lastBag` nothing changes; items, specialty-bag blocks and the keyring are not looked at.
- **Decision, state**: `Sorter.lua` keeps the bag ID and its size, in memory only.
  `ns.Empty.EmptySize(slots, bag)`, pure, gives the size of an ordinary bag that is completely empty,
  else nil. It decides both when the order begins and when it ends:

  | Spec | Where |
  |---|---|
  | begins: run ended, not by the window, bag ordinary and empty | `finish` |
  | ends: the bag holds an item; is taken off; its size or kind changed | `Sorter.LastBag()`: `EmptySize` differs from the stored size |
  | ends: another emptying starts | `Sorter.Empty`, once the run has begun |
  | ends: the window closes | `Sorter.WindowClosed()` |

- **When it is checked**: `layoutAll` asks `Sorter.LastBag()`, so a layout never uses an order that has
  ended. `Sorter.OnBagsSettled` asks too, which covers combat: an item that enters the bag and leaves it
  before combat ends has still ended the order. Once ended, it does not come back.
- **The bag's identity is its bag ID, its size and being ordinary**: what the `Inventory` records hold.
  A swap with, or a trade of places between, *empty ordinary bags with the same number of slots* is not
  noticed, even if they are different items. The spec accepts this (§ Assumptions). It is
  harmless: those slots stay last until another condition ends it. Telling two such bags apart would
  need the item in the bag slot, a client call Bagger does not use yet.
- **A bag on the cursor** keeps its slots until it is really taken off (assumed from the client's
  behaviour elsewhere, **UNVERIFIED**, checklist row 38), so the order stays. No code looks at the cursor.
- **Closing the window**: `onFrameHide` calls `Sorter.WindowClosed()`: it stops a run (`WINDOW`, whose
  end lays out and sets no order), or, when an order applies, ends it and asks for a layout. Never both.
  In combat that layout waits for the end of combat, also when the window is opened again before.
  `OnHide` also fires when the game hides its whole interface (Alt+Z). That already stops a run as if the
  window had closed, and it ends the order in the same way: the spec counts it as closing the window (edge
  case; row 42).
- **Last move not settled at the end** (a cancel, combat): the bag still holds the item in the last scan,
  so no order begins, even if the bag turns out empty a moment later. The spec says so in an edge case, and
  FR-025 treats the late move as a change after the end.
- **Alternatives considered**: sorting in `Inventory:OrderedSlots` (rejected: the planners need bag
  order); a field on the slot records (rejected: scans reuse and drop records); keeping the state in
  `UI/Frame.lua` (rejected: hardly unit-tested, and the start and end of a run are known in `Sorter.lua`).

## R14 - Nothing new from the client

No new client function, event, frame, setting, text or saved value, and no gate. The amendment uses
calls that are already in use, and its UI work in combat is limited to what `UI:Refresh` already does
there.

## Gate results

Run by the player on 2026-12-24 (T001) on the ruRU client.

**G1 - PASS.** Line 1 printed `5` and three function values, so `IsControlKeyDown`,
`IsAltKeyDown` and `IsMetaKeyDown` exist. Lines 2 and 3 printed nothing and gave no error.

Click d (plain right-click, bag 1), in the printed order. After `RightButton` come the script's
third argument, Shift held (`false`: not held), cursor has an item, and the time:

```text
1 OnMouseDown RightButton nil false false 3936.679
1 OnMouseUp RightButton true false false 3936.739
1 PreClick RightButton false false false 3936.739
game ToggleBag 1 3936.739
1 OnClick RightButton false false false 3936.739
```

Click a with the quickstart lines: only the tail of the output was received (`game` lines for
`ToggleBag 0`, `ToggleBackpack`, `OpenBackpack`, `OpenBag` 1 to 5 and `ToggleAllBags`, then
`1 OnClick RightButton false true false`, all at 3991.449). It was repeated with a shortened test
that joins each click into one line: `S` = Shift held, `+` / `-` = `BaggerFrame` shown / hidden,
`g` = a call of one of `ToggleBackpack`, `ToggleBag`, `ToggleAllBags`, `OpenAllBags`,
`CloseAllBags`, `OpenBag`, `CloseBag`, the number = `GetTime()` modulo 100, the last value =
`CursorHasItem()` one second later.

Click a (first bag):

```text
1 OnMouseDownS+47.93 OnMouseUpS+48.01 PreClickS+48.01 gS-48.01 gS-48.01 gS+48.01 gS+48.01 gS+48.01 gS+48.01 gS+48.01 gS-48.01 OnClickS-48.01  false
```

Click b (reagent bag):

```text
5 OnMouseDownS+60.38 OnMouseUpS+60.47 PreClickS+60.47 gS-60.47 gS-60.47 gS+60.47 gS+60.47 gS+60.47 gS+60.47 gS+60.47 gS-60.47 OnClickS-60.47  false
```

Click c was not done with the window closed: the third line again starts with the window open
(`+`) and looks like a:

```text
1 OnMouseDownS+86.35 OnMouseUpS+86.42 PreClickS+86.42 gS-86.42 gS-86.42 gS+86.42 gS+86.42 gS+86.42 gS+86.42 gS+86.42 gS-86.42 OnClickS-86.42  false
```

It decides nothing that is built; checklist row 4 covers the closed window.

The player was asked about menus or other windows and did not mention any.

Matching row of the G1 table: "`PreClick` once, every `game` line after it and with the same time":
as expected, the design as planned. Without the hold the window would end closed.

**G2 - PASS for the first line and click a; click b postponed.** The first line and the clicks were
entered separately, and the click line asked `SpellIsTargeting` only.

- First line: two function values, so `SpellIsTargeting` and `SpellCanTargetItem` both exist.
  Matching row: "both functions", `SpellIsTargeting` is used.
- Click a (nothing waiting): `OnMouseDown=false OnMouseUp=false PreClick=false`
- Click b: **postponed** at the player's decision (2026-12-24). No row of the outcome table applies
  yet, and whether a waiting effect is reported is UNVERIFIED. T010 must run it first and stays open
  until checklist rows 30 and 31 pass.

**Variant built**

- Handler script: `PreClick` (one call, on release).
- Hold: for the current tick. No duration, so the contract and the data model stay as they are.
- Spell function: `SpellIsTargeting`, with `SpellCanTargetItem` as fallback.
- Waiting spell from `OnMouseDown`: not remembered, unless the postponed click b asks for it.

Nothing is waiting for a decision of the player.

## Offline check results

Run on 2026-12-24 (T009, quickstart §1) at `c9c2409`, compared with the start commit `84e211c`.
Nothing here was verified in game; that is T010 (quickstart §4). These results are for T001 to T009. The
amendment (R10 to R14) needs its own check; it changes `Inventory.lua` and `Logic/Layout.lua`, which
are listed as unchanged below.

| Check | Result |
|---|---|
| `luacheck .` | PASS: 0 warnings, 0 errors in 50 files |
| `busted` | PASS: 904 successes, 0 failures, 0 errors, 0 pending. In two parts: `empty_spec.lua` 42 successes, all other specs 862 successes, no failures, errors or pending |
| `git diff 84e211c HEAD -- tests/unit/{sort,sorter,hooks}_spec.lua` | PASS: only added lines (375, 339 and 72), none removed |
| `git diff 84e211c HEAD -- tests/unit/bagbar_spec.lua` | PASS: one existing line differs, the hook count of a bag button (3 to 4; the backpack stays at 3). The other lines are added: a header comment line, `IsShown` in `mockFrame` and a new `describe` block. `mockFrame.fire` is unchanged |
| The other specs that existed | PASS: only `baghover_spec.lua` changed, 30 added lines and none removed. New: `compat_click_spec.lua`, `empty_spec.lua`, `locale_spec.lua` |
| Files the contract § Project files lists as unchanged (`Inventory.lua`, `Core.lua`, `Logic/{DB,Layout}.lua`, `UI/{ItemButtons,Legend,Skin,Money}.lua`) | PASS: the diff is empty |
| `git diff 84e211c HEAD -- Bagger.toc` | PASS: one added line, `Logic/Empty.lua` after `Logic/Sort.lua`; `## Version:` unchanged |
| `grep` for `PickupContainerItem` in the addon's Lua files (tests aside) | PASS: `Compat.lua` only |
| `grep` for `PickupItem` and `ClearCursor` in the addon's Lua files (tests aside) | PASS: defined in `Compat.lua`, called from `Sorter.lua` only |
| `grep -rn "RegisterForClicks" UI/BagBar.lua` | PASS: no match |
| `Logic/Empty.lua` uses no WoW API | PASS: read the file; it uses Lua's own functions and `ns.Sort.Accepts` only |
| No new global, event, `OnUpdate`, frame, setting or saved value | PASS: read the diff of the `.lua` files outside `tests/` and of `.luacheckrc`, whose six new names are all in `read_globals`. The one new hook is `HookScript` `PreClick` on the bag buttons; `C_Timer.After` is the watchdog the sort already had; `Logic/DB.lua` is unchanged |
| Unit coverage listed in quickstart §1 | PASS: a spec case was found for every item of the list; none added |

### Amendment (T011 to T016)

Run on 2026-12-24 (T017, quickstart §1) at `20c178c`, compared with the merged code before the
amendment, `2f2f287`. Nothing here was verified in game; that is T010 (quickstart §4).

| Check | Result |
|---|---|
| `luacheck .` | PASS: 0 warnings, 0 errors in 51 files |
| `busted` | PASS: 995 successes, 0 failures, 0 errors, 0 pending (baseline 904 at `2f2f287`, 91 more). In two parts: `empty_spec.lua` 52 successes, all other specs 943 successes. `busted --shuffle`: 995 successes, no failures, errors or pending |
| `git diff 2f2f287 HEAD -- tests/unit/{empty,sorter}_spec.lua` | PASS: existing lines differ only in the seven cases of R10, and only in the expected destination: 4 lines in three cases of `empty_spec.lua` (97 added), 6 lines in four cases of the "emptying" block of `sorter_spec.lua` (394 added) |
| `git diff 2f2f287 HEAD -- tests/unit/{layout,inventory}_spec.lua` | PASS: only added lines (98 and 120), none removed |
| The other specs that existed (`sort`, `hooks`, `bagbar`, `baghover`, `compat_click`, `locale`, `itembuttons` and all others) | PASS: unchanged, as is `tests/helpers/`. The one new spec is `steady_window_spec.lua` |
| `git diff --name-status 2f2f287 HEAD -- '*.lua' '*.toc' .luacheckrc`, tests aside | PASS: only `Inventory.lua`, `Logic/Empty.lua`, `Logic/Layout.lua`, `Sorter.lua` and `UI/Frame.lua` |
| Files the contract § Project files lists as unchanged for the amendment (`Bagger.toc`, `.luacheckrc`, `Core.lua`, `Compat.lua`, `Logic/{DB,Sort,Hooks,BagHover}.lua`, `UI/{BagBar,ItemButtons,Legend,Skin,Money}.lua`, `Locale/`) | PASS: the diff is empty |
| `grep` for `PickupContainerItem` in the addon's Lua files (tests aside) | PASS: `Compat.lua` only |
| `grep` for `PickupItem` and `ClearCursor` in the addon's Lua files (tests aside) | PASS: defined in `Compat.lua`, called from `Sorter.lua` only |
| `grep -rn "RegisterForClicks" UI/BagBar.lua` | PASS: no match |
| `Logic/Empty.lua` and `Logic/Layout.lua` use no WoW API | PASS: `luacheck --std lua51 --no-config` on the two files reports 0 warnings and 0 errors, so they read no global outside Lua 5.1 |
| No new client function, global, event, `OnUpdate`, frame, setting, text or saved value (R14) | PASS: read the diff of the five changed files. No added line creates a frame, registers an event, sets or hooks a script, starts a timer or names `ns.L` or `BaggerDB`; `.luacheckrc` is unchanged and `luacheck .` is clean |
| Unit coverage listed in quickstart §1 "Added by the amendment" | PASS: a spec case was found for every item of the list; none added |

## Checklist results

T010, finished on 2026-12-24 (final results below). First run by the player with the build at `2f2f287` (quickstart §4).

- **Gate G2 click b (postponed in T001) - PASS**, 2026-12-24. The player reported it as passed
  against these expectations: `PreClick=true` with an effect waiting, nothing moved, and the
  waiting-effect message appeared. The printed line was not pasted, and whether the cursor still
  waited afterwards was not said. Matching row: "`true` at `PreClick`", the check as planned.
- **First emptying of the first bag - PASS**, 2026-12-24, as reported: part of row 2 (the other bags
  are still to be run).
- **Taking the emptied bag off - works, after a false alarm**, 2026-12-24. The player first could not
  put the emptied bag 2 anywhere (free slots then: backpack, bags 1, 3 and 5: 0; bag 2: 14; bag 4: 5)
  and reported that it dragged without Bagger. Later, with Bagger on, a drop on the bag bar printed
  `OnReceiveDrag=false` (the cursor was empty afterwards), and after the advice to drop bag 2 on
  bag 4's button the player reported "now it works". No code was changed in between. The likely cause
  is that the places tried had no room; the first report is not fully explained.
- **Reported by the player, closed by row 33 (below)**: the window reshuffled after every move of an emptying (slots are
  shown in bag order and redrawn per move). Not covered by the spec; no item outside the clicked bag
  is moved.

### Build with the amendment (T011 to T017)

Run by the player on 2026-12-24 with the build at `4782fd0`. Only rows run on this build
count (quickstart §4).

- **Rows 30, 31, 32, 33, 35, 36 and 43: PASS**, as reported together ("All seven passed"), without notes
  per row. Rows 30 and 31, which the feature needs, are therefore met. It was not said whether the game
  allowed a bag to be changed in combat (part of row 43), whether something was looted during the fight
  in row 35, or which item was waiting in rows 30 and 31.
- **Rows 1 to 29, 34 and 37 to 42: PASS**, as reported together ("All others passed"), without notes per
  row and with no row given as N/A. This covers row 29 (enUS client) as well.
- **Row 21, without measurements**: passed as reported, but the player did not time the runs, so there are no
  times and no latency. SC-004 (slowest at most 15 s) is not confirmed by a measurement.
