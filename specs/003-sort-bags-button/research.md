# Research: Sort Bags Button

No NEEDS CLARIFICATION items remain in the plan. Several decisions depend on client behaviour that
cannot be checked here; they are marked **VERIFY IN-GAME** and listed as gates G1-G9 in
[quickstart.md](./quickstart.md) §3. R10-R12 were added after the clarification session of
2026-12-19 (spec § Clarifications). R13-R15 were added by the second planning pass (2026-12-19),
which re-checked the first draft against the spec, the constitution and the code; they close gaps
the draft left (a refused drop, the window's order inside a group, a player's item use). Where a
later decision amends an earlier one, the earlier text has been updated in place. "Verified" below
means checked against the code or the 001 research in this repository.

## R1 - Moving items from addon code (gate for the whole feature)

- **Decision**: Move items with the container "pickup" function, called twice per move (pick up the
  source slot, then pick up the destination slot, which drops or swaps). It is reached only through
  `ns.Compat.PickupItem(bag, slot)`: `C_Container.PickupContainerItem` when present, else the global
  `PickupContainerItem`; `nil` when neither exists (then the button reports that sorting is
  unavailable and nothing else changes). **VERIFY IN-GAME (G1, G2)**
- **Rationale**: On Classic-style clients this function is not protected and may be called outside a
  hardware event, which is how existing bag sorters work. `C_Container` exists on this client
  (001 R2, verified), so the `C_Container` path is expected to be the active one. Principle I
  requires the feature check and the gate.
- **Alternatives considered**: the game's built-in sort (`C_Container.SortBags` / `SortBags`) was
  rejected by the user's clarification (Bagger's own order is wanted). Asking for one click per move
  is the fallback only if G2 fails; it would change the spec (see spec Assumptions), so a failed G2
  goes back to the user before any implementation.

## R2 - Pacing: event-driven, one move at a time

- **Decision**: After each move the run waits until (a) `ns.Inventory` has flushed a bag update
  that came after the move and (b) neither slot of the move is locked; then it plans the next move
  from the fresh scan. The two conditions may arrive in either order (the client does not promise
  whether the unlock or `BAG_UPDATE_DELAYED` comes first), so the run remembers that it has seen
  the flush and goes on at whichever event completes the pair. `ns.Inventory` forwards two
  notifications to the sorter (after its own work): "bags settled" at the end of a
  `Inventory.Flush` that rescanned at least one bag, and "lock changed" from `ITEM_LOCK_CHANGED`.
  A single `C_Timer.After(3, ...)` watchdog per wait (ignored when the run or step has moved on)
  ends a run whose move never settles or whose next slot stays locked. No `OnUpdate`.
- **Rationale**: Principle III (one step at a time, respect `ITEM_LOCK_CHANGED`), Principle IV
  (event-driven, no polling). Reusing the Inventory flush means the sorter always plans from the
  same scanned data the window shows (spec FR-014) and there is no second scan. `C_Timer.After`
  and `BAG_UPDATE_DELAYED` exist on this client (001 R7, verified).
- **Alternatives considered**: a fixed delay between moves (rejected: either too slow or races the
  server); several disjoint moves per update from the start (not the default: Principle III says
  one step at a time; allowed later under the condition in R8); a separate event frame for the sorter listening to the bag events
  itself (rejected: handler order between frames is not defined, so the sorter could plan from a
  stale scan).

## R3 - Planner: stateless, recomputed after every move

- **Decision**: `ns.Sort.NextMoves(slots, maxMoves)` (pure; one move by default, R8; regions and
  the stow step are added by R10) looks at the current slots and
  returns the next move, or nothing when the bags are sorted:
  1. **Merge**: if an item has two or more partial stacks (`count < maxStack`), move the smaller
     partial onto the larger one.
  2. **Place**: otherwise compute the target order (R4) over the general-purpose slots in bag
     order. At the first slot whose content differs from its target, pick the slot further on that
     holds the wanted stack and exchange the two.
  The run keeps no list of planned moves; every step is planned from what is in the bags now.
- **Rationale**: Loot, a quest reward or a slow server cannot invalidate a stored plan (spec edge
  cases). Each merge empties a stack or fills one, and each exchange fixes at least one slot for
  good, so the number of moves is bounded (at most partial stacks + stowable items + occupied
  slots; the run's step limit of 3 x sortable slots is far above it). A full inventory needs no
  free slot because an exchange is a swap.
- **Alternatives considered**: computing the full move list once (rejected: stale as soon as
  anything else changes); minimum-move cycle sort with a stored permutation (rejected: same
  staleness, little gain).
- **Stack identity**: two slots hold "the same content" when item ID and count are equal. The link
  is not compared, so a move is never spent swapping two identical stacks.
- **Same item, different counts**: exchanging a full stack with a partial stack of the same item
  is done by dropping the larger onto the smaller; the game fills the smaller and returns the rest,
  which gives the same result as a swap (so does a plain swap, if that is what the client does).
  **VERIFY IN-GAME (G6)**. If the game refuses or does nothing, the run ends with `STUCK` (R13,
  R6) instead of looping.

## R4 - Sort order (spec FR-006, FR-007)

- **Decision**: Compare two occupied slots by, in order:
  1. pinned rank (`ns.Layout.PINNED_ITEMS`; pinned before everything else),
  2. category display order (`ns.Categories`, the slot's existing `category`),
  3. quality, higher first,
  4. class ID, then subclass ID, ascending,
  5. item ID, ascending,
  6. count, larger first,
  7. current bag order (only to give `table.sort`, which is not stable, a total order; it decides
     nothing visible because slots that tie on 1-6 hold the same content).
  Empty slots come last. No name or localized string is used. Steps 3-6 are spec FR-007 rules 1-5
  (class ID and subclass ID are its "item type" and "item subtype").
- **Missing attributes**: nothing is guessed (spec edge case). A slot whose quality, class ID,
  subclass ID or maximum stack size is unknown makes the bags "not ready" (R5) and no move is
  planned.
- **Same ID, different instance**: two items with one item ID and one count (for example two
  random-suffix pieces of gear) count as the same content, as the spec's "identical stacks" do, so
  no move is spent exchanging them (spec FR-007b).
- **Pinned items** (spec FR-007c): the pinned rank leads, so they are first in pinned-list order;
  copies of one pinned item tie on steps 2-5 and fall through to "larger stack first".
- **Rationale**: Matches the window's existing order so the bags and the window agree; numeric IDs
  only (the client is ruRU, CLAUDE.md). Item ID as the last item key keeps identical items together.
- **Alternatives considered**: item level or equip slot inside Equipment (rejected for now: more
  facts to read for a small gain, YAGNI); name order (rejected: locale-dependent).

## R5 - New item fact: maximum stack size

- **Decision**: `ns.Compat.GetSlotFacts` adds `maxStack`: the 8th return of `GetItemInfo` for the
  slot's link or item ID, `nil` when the item data is not loaded. The same single `GetItemInfo`
  call also supplies the class and subclass IDs (as today) and, only when the container API gave
  no quality or a negative one, the quality (3rd return). An occupied sortable slot is **ready**
  when `facts.quality`, `facts.classID`, `facts.subclassID` and `facts.maxStack` are all numbers;
  otherwise the run stops with a message (spec edge cases "quality or kind is not known yet",
  "details not yet loaded"). Readiness is tested on the facts, not on `slot.pending`: a quest item
  is classified without a class ID and would otherwise pass. **VERIFY IN-GAME (G5)**
- **Rationale**: `GetItemInfoInstant` is missing on this client and `GetItemInfo` is already the
  active path for class IDs (001 R3, verified); the same call already runs once per slot per scan,
  so reading one more return value costs nothing.
- **Alternatives considered**: `GetItemStackCount`/`C_Item` helpers (rejected: not known to exist
  here); merging without knowing the maximum by trial and error (rejected: wasted moves).

## R6 - When a run stops (spec FR-011, FR-012)

- **Decision**: A run ends as done (the `done` action: `NextMoves` returns nothing; no message)
  or with a stop reason. Every stop reason except `CANCELLED` prints one localized line. The names
  are those of data-model.md § Sort run.

  | Reason | Trigger |
  |--------|---------|
  | `CANCELLED` | a click on the button during a run (R11); no message |
  | `COMBAT` | click while `InCombatLockdown()`; also any later check that finds the player in combat |
  | `COMBAT_STARTED` | `PLAYER_REGEN_DISABLED` during a run; its own message (spec US3-2, FR-012) |
  | `CURSOR` | the cursor holds something at the click or before a move (`CursorHasItem`, else `GetCursorInfo`) |
  | `PLAYER` | a lock event for a bag slot that is not part of the run's current move, or a lock event without a bag slot (equipped gear) |
  | `CHANGED` | after a move settled, a sortable slot outside the move holds something else than when the move was issued: the player used an item, or loot arrived (R15) |
  | `WINDOW` | `BaggerFrame` is hidden |
  | `INTERACTION` | `MERCHANT_SHOW/CLOSED`, `BANKFRAME_OPENED/CLOSED`, `MAIL_SHOW/CLOSED`, `TRADE_SHOW/CLOSED` |
  | `NOT_READY` | an occupied sortable slot lacks quality, class ID, subclass ID or `maxStack` (R5) |
  | `TIMEOUT` | the watchdog fired: the move did not settle, or a needed slot stayed locked, for 3 s |
  | `STUCK` | the game refused a drop that was not a move into a specialty bag (R13); a move settled, its slots are unlocked and look exactly as before; or the step limit (3 x sortable slots) was reached |
  | `UNAVAILABLE` | `ns.Compat.PickupItem` is nil |

  A stopped run never resumes; the next click starts a new run from the current bags. The sorter
  never clears a cursor the player filled, so an item the player holds stays on the cursor (the
  one narrow use of `ClearCursor` is R13).
- **Order of checks after a settle**: stop conditions first; then "a slot of the move is still
  locked" means wait; only then "nothing changed" means stuck. A bag update caused by something
  else can arrive while the move's slots are still locked and unchanged, and must not be read as
  "stuck".
- **Rationale**: Principle III ("stop cleanly when interrupted", "never leave items in an unknown
  state"): a move is two calls made in the same frame, followed by the cursor check of R13, so
  the cursor is never left holding an item by Bagger; stopping only ever happens between moves.
- **Events**: the interaction events are registered with `pcall`, like the optional events in
  `Inventory.RegisterEvents`; a rejected name is skipped. **VERIFY IN-GAME (G4)**
- **Alternatives considered**: pausing in combat and resuming afterwards (rejected: spec FR-004,
  no unattended resume).

## R7 - The button and its icon (spec FR-001 to FR-003, FR-013)

- **Decision**: A 20x20 title-bar button left of the "separate groups" button. Art: the atlas
  `bags-button-autosort-up` (the default clean-up button) through `SetNormalAtlas`, when
  `ns.Compat.HasAtlas` says the client has both; otherwise the **fallback art**, which is fixed in
  the code from the result of gate G3: the icon texture `Interface\Icons\INV_Pet_Broom` if G3
  shows a broom, else the existing text title button with `ns.L.SORT_BUTTON` ("S" / "С"). Until
  G3 is run the fallback is the text button, which always renders. Tooltip `ns.L.SORT`. While a
  run is active the button looks busy and a click cancels the run (R11): an icon button has its
  icon desaturated and its highlight locked; the text button has its highlight locked only.
  **VERIFY IN-GAME (G3)**
- **Why the fallback is chosen at design time**: setting a texture path that does not exist does
  not fail, so the code cannot notice a missing broom icon and would show an empty button
  (FR-002). The atlas, in contrast, can be looked up before use.
- **Routing**: the atlas lookup (`C_Texture.GetAtlasInfo`) is a newer-client API, so it sits in
  `ns.Compat.HasAtlas(name)` like every other feature check (CLAUDE.md hard rule 1).
- **Rationale**: The user asked for the default button's icon; atlas names differ between client
  families, so two fallbacks keep FR-002's "still visible and clickable". The button is an ordinary
  (non-secure) button, so enabling/disabling it is allowed at any time (Principle II).
- **Alternatives considered**: copying the art into the addon (rejected: not ours to ship, and
  unnecessary).

## R8 - Speed (spec SC-003, FR-010; clarified 2026-12-19: speed wins)

- **Decision**: The planner is `ns.Sort.NextMoves(slots, maxMoves)`: it returns up to `maxMoves`
  moves that share no slot. The driver passes `ns.Sort.BATCH`, which is **1** at first (one move
  per settled update, R2). Measure a full shuffled inventory in game with the procedure of
  quickstart S12 (3 runs, the slowest counts). If it misses 15 seconds: run gate G9, confirm the
  Complexity Tracking entry in plan.md with the measured numbers, raise `BATCH` to 4 and
  re-measure; if that still misses, raise it to 8 (the maximum, spec FR-010) and re-measure. If 8
  still misses, stop raising and take the numbers back to the user.
- **Rationale**: Each move needs a server answer, so a badly shuffled full inventory can need
  close to one round trip per occupied slot. The user decided that the 15-second target outranks
  strict one-at-a-time moving. Building the batch shape in from the start makes the later change a
  constant, not a redesign, and keeps the default inside Principle III.
- **Safety of a batch**: moves in a batch touch different slots, every move is still a pickup pair
  issued in one frame, and the run still waits until all their slots are unlocked and the bags have
  settled before planning again; the no-progress check applies to the batch as a whole.
  Whether the client accepts a second pickup pair while the first pair's slots are still locked
  is not covered by G2 (its pairs are a second apart). **VERIFY IN-GAME (G9)**, only if `BATCH` is
  to be raised.
- **Alternatives considered**: relaxing SC-003 (rejected by the user); batching from day one
  (rejected: an unneeded constitution deviation if the measurement passes).

## R9 - Effect on earlier documents and checks

- 001 FR-006 and the README say Bagger never moves items; 001's offline grep check expects no
  `PickupContainerItem` anywhere. This feature supersedes that for the sort only: the pickup call
  may appear in `Compat.lua` and nowhere else, and the only caller of `ns.Compat.PickupItem` is the
  sorter. The tasks include updating the README, a note in 001 `spec.md` and the narrowed grep.
- 001 `data-model.md` § CategorySection says a category section is in bag order; R14 changes that
  for slots in specialty bags, and 001's `layout_spec.lua` cases are extended to match.
- Constitution Principle III already allows sorting under the conditions in R2 and R6; no
  amendment is needed. CLAUDE.md hard rule 3 ("except from the player's click") is met: a run
  starts only from the button's click (spec FR-004).

## R10 - Specialty bags (spec FR-005a, FR-005b; clarified 2026-12-19)

- **Decision**: Sorting works on **regions**: the general-purpose slots form one region; every
  carried specialty bag (bag family not 0, keyring excluded) is a region of its own. Each slot
  record carries its bag's family (`slot.family`, 0 for general-purpose) and each item its item
  family (`facts.itemFamily`). A specialty bag accepts an item when the two family bit masks
  overlap. The planner's order of work (amends R3):
  1. **Merge** partial stacks inside a region, and from the general region onto a partial stack of
     the same item in a specialty bag (never the other way).
  2. **Stow**: an item in the general region that a specialty bag accepts moves to the first empty
     slot of the first such bag in bag order.
  3. **Place** inside each region, the general region first, then each specialty bag in bag order,
     with the order of R4.
- **Item family source**: `C_Item.GetItemFamily(itemID or link)` when it exists, else the global
  `GetItemFamily`, through `ns.Compat` (feature-checked). On this client only the `C_Item` form
  exists (gate G7, verified 2026-12-20). It returns nil until the client has loaded the item.
  When both are missing or the call returns nil, `facts.itemFamily` is nil: nothing is stowed, and regions are
  still sorted inside. The bag family is already read by `ns.Compat.GetBagFamily` (001 R13,
  verified). **VERIFY IN-GAME (G7)**
- **If the game refuses a move into a specialty bag** although the masks overlap (a stow, or a
  merge from the general region onto a stack in a specialty bag), the item is put back (R13) and
  the run remembers the pair (item ID, destination bag) as refused until it ends. `NextMoves` is
  given that set and plans no further move of that item into that bag, so the item stays in the
  general region and is placed there with the rest; the run goes on and prints nothing for it
  (spec FR-005a, clarified 2026-12-19). The set is dropped when the run ends, so the next click
  tries once more. G7 still checks the common case by hand before implementation.
- **Reagent bag (amended 2026-12-20, T038, after checklist row S4 failed)**: the client has a
  reagent bag slot (`NUM_BAG_SLOTS` 4, `NUM_REAGENTBAG_SLOTS` 1, bag 5) and
  `GetContainerNumFreeSlots(5)` reports family 0 for it, so the family rule took its slots for
  general-purpose slots and the game refused the moves ("only reagents"). A reagent bag is now a
  specialty bag told by its bag ID (`ns.Compat.IsReagentBag`), a region of its own. It accepts an
  item when the client's crafting-reagent flag is `true` (17th return of `GetItemInfo`; gate G5
  showed the return exists). Read in game 2026-12-20 for items in bags 0 to 4 (link, item family,
  flag): two dusts and two essences `64 true`; a seed `32 false`; an enchanting rod `64 false`.
  So the item family cannot stand in for the flag. NOT VERIFIED: that the game takes every item
  with the flag into the reagent bag; a refused stow is skipped as for any specialty bag (below).
  Side effect outside the sort: the reagent bag's slots now count as specialty slots in the
  window too (dimmed when empty, left out of the free/total numbers, listed after the
  general-purpose slots inside a group), as 001 FR-005 says for specialty bags.
- **Rationale**: Bit masks are what the game itself uses to decide what a bag accepts, so no list of
  item IDs or names is needed (the client is ruRU). Never moving out of a specialty bag makes the
  stow step one-directional, so it cannot loop with the place step.
- **Pure logic**: Lua 5.1 has no bit operators and `Logic/` may not call the client's `bit`
  library, so the overlap test is a small arithmetic helper in `Logic/Sort.lua`, unit-tested.
- **Alternatives considered**: a hard-coded table of ammo, shard and herb item IDs (rejected:
  incomplete on a client with post-vanilla items); letting the game reject a wrong drop (rejected:
  an error message per attempt and a wasted move).

## R11 - Cancelling with a second click (spec FR-013; clarified 2026-12-19)

- **Decision**: A click while a run is active stops it with reason `CANCELLED`, which prints
  nothing. The button stays enabled during a run; it looks busy (icon desaturated, highlight
  locked) and its tooltip is `ns.L.SORT_CANCEL`.
- **Rationale**: The player asked for it; a stop between moves is already a safe state (R6).
- **Alternatives considered**: a separate cancel button (rejected: more title-bar clutter).

## R12 - Keyring

- **Decision**: Keyring slots are in no region and are never passed to `PickupItem`.
- **Rationale**: The clarification covers specialty bags; the game puts keys on the keyring by
  itself, and feature 002 already shows it as its own block.

## R13 - A drop the game refuses (Principle III: "never leave items in an unknown state")

- **Decision**: Right after each pickup pair, in the same call, the sorter asks
  `ns.Compat.CursorBusy()`. The cursor was empty before the pair (checked), so an item on it now is
  the one the sorter just picked up and the game refused to drop. The sorter then calls
  `ns.Compat.ClearCursor()` once, which puts that item back in its source slot, and issues no
  further move of the batch. If the refused move went into a specialty bag, the run records it as
  refused and carries on (R10); any other refused move stops the run with `STUCK`. `ClearCursor` is called nowhere else and never
  when the cursor was busy before the pair. **VERIFY IN-GAME (G8; G2 also prints the cursor state
  after a successful pair)**
- **Rationale**: The first draft assumed a pair always leaves the cursor empty. A refused drop (a
  bag that does not take the item after all, an unexpected stacking rule) leaves the picked-up item
  on the cursor with its slot locked, which is exactly the unknown state Principle III forbids,
  and with `BATCH > 1` the next pair would drop it somewhere unplanned. Because both calls and the
  check run in one frame, the player cannot have put anything on the cursor in between.
- **Alternatives considered**: leaving the item on the cursor and stopping (rejected: the player
  did not pick it up); waiting for the watchdog (rejected: three seconds with an item on the
  cursor).

## R14 - The window's order inside a group (spec US4-6 and edge case "both kinds of bags")

- **Decision**: `ns.Layout.Group` lists, inside each category section, the slots of
  general-purpose bags first and then the slots of specialty bags, each part in bag order. The
  PINNED, EMPTY and KEYRING sections are unchanged (EMPTY already does this).
- **Rationale**: Today a category section is in plain bag order, so a specialty bag equipped
  between two general-purpose bags puts its items in the middle of the group, and a sorted general
  region would look broken in the window. The spec's edge case asks for exactly this order. With
  no specialty bag, or one in the last bag slot, the window looks the same as before (spec
  FR-007d). It is a few lines of pure logic with a unit test, and no item moves because of it.
- **Confirmed by the user (2026-12-19)**: this order applies at all times, also between sorts;
  spec FR-007d names it as the one change to the window's order.
- **Alternatives considered**: sorting the window's sections by the sort key (rejected: spec
  FR-007d, the window shows the bags as they are between sorts); leaving it (rejected: fails US4-6
  for players with a specialty bag in a middle slot).

## R15 - The player uses an item, or loot arrives, during a run (spec US3-3, edge case)

- **Decision**: When a batch is issued, the run records the content (item ID and count) of every
  sortable slot. When the move has settled, any slot outside the batch whose content differs stops
  the run with `CHANGED` and one message. The record lives in two arrays owned by the run and
  reused for every batch.
- **Rationale**: A lock event shows a pick-up, but using a potion or receiving loot locks nothing,
  so the first draft would have kept sorting after the player used an item, against US3-3. The
  spec lets loot either be taken into account or stop the sort; stopping is the one rule that
  covers both cases and never works against what the player just did. The planner is still
  stateless (R3), so the next click sorts the new contents.
- **Known limit, accepted by the user (2026-12-19)**: using an item that is not consumed (the
  Hearthstone, a reusable trinket) locks nothing and changes no slot, so the run carries on. That
  is harmless: nothing the sorter plans from has changed. The spec (US3-3, US3-4, FR-011) now says
  the sort stops for actions that lock or change a bag slot.
- **Alternatives considered**: carrying on and replanning (rejected: cannot tell loot from an item
  use); hooking `UseContainerItem` or watching spell-cast events to catch every use (rejected:
  more surface, Principle II prefers no hooks, and the user accepted the limit).

## Gate results

In-game results of the gates in [quickstart.md](./quickstart.md) §3, as the user reported them.

### G1 - pickup and cursor functions exist (T001): PASSED, 2026-12-19

Client line (15:28:08):

```text
function: 0000023DE32E01E0 nil function: 0000023EA058CB20 function: 0000023EA058CE68 function: 0000023EA058CA08
```

| Value | Result | Decision |
|-------|--------|----------|
| `C_Container.PickupContainerItem` | function | `ns.Compat.PickupItem` resolves to this form; it is the active path |
| `PickupContainerItem` (global) | nil | the legacy fallback stays in `Compat` as a feature check but is not used on this client |
| `CursorHasItem` | function | `ns.Compat.CursorBusy` uses it |
| `GetCursorInfo` | function | available as the fallback |
| `ClearCursor` | function | the refused-drop recovery of R13 can be built (its behaviour is still gate G8) |

Nothing is missing, so nothing has to be raised before T007. R1 is confirmed for the "exists"
part; "callable several times after one click" is gate G2.

### G2 - several moves after one click (T002): PASSED, 2026-12-19

Client line (15:28:38): an empty line, then both swaps.

| Check | Result |
|-------|--------|
| Cursor right after the first pickup pair | empty. The `print(GetCursorInfo())` line was blank: on an empty cursor `GetCursorInfo()` returns no value at all, so `print` shows an empty line, not the word `nil` |
| Backpack slots 1 and 2 | swapped |
| Backpack slots 3 and 4 (issued one second later from a timer, outside the click) | swapped |
| "Action blocked" or other error | none reported |

The user's words were "Both pairs swapped". The exact timing of each swap and the absence of an
error message were not stated separately; no error was mentioned.

Decision: the client lets an addon issue a pickup pair from a timer callback, outside the
hardware event of the click, so a run of several moves after one click can be built as specified
(R1, R2; spec § Assumptions). The hard stop is lifted: Phase 2 may start. A pickup pair leaves the
cursor empty, as R13 expects.

Correction that follows from this result: wherever a gate expects `print(GetCursorInfo())` to
"print `nil`" for an empty cursor (G2, G8, G9), the real output is an empty line. `quickstart.md`
§3 is corrected accordingly. `ns.Compat.CursorBusy` is not affected: it tests
`GetCursorInfo() ~= nil`, which is false for "no value".

### G3 to G8 - fallback choices (T003): recorded 2026-12-20

All run by the user on 2026-12-20 (client clock 11:57 to 12:17). None of them blocks.

| Gate | What the client showed | Decision |
|------|------------------------|----------|
| G3 line 1 | `function: 000002A0C59F38C8 table: 000002A1B9AD7FB0` | PASSED. `SetNormalAtlas` exists and the atlas `bags-button-autosort-up` is known: the button uses the default clean-up icon (T018) |
| G3 line 2 | a broom icon appeared in the middle of the screen (screenshot from the user) | PASSED. `Interface\Icons\INV_Pet_Broom` exists: it is the fallback art constant in `UI/Frame.lua`; the text button is not needed (R7) |
| G4 | `true true` for all nine names: `MERCHANT_SHOW`, `MERCHANT_CLOSED`, `BANKFRAME_OPENED`, `BANKFRAME_CLOSED`, `MAIL_SHOW`, `MAIL_CLOSED`, `TRADE_SHOW`, `TRADE_CLOSED`, `PLAYER_REGEN_DISABLED` | PASSED. T022 registers all of them; none is skipped (R6) |
| G5 | Hearthstone: `1 INVTYPE_NON_EQUIP_IGNORE 134414 0 15 0 1 0 nil false` (8th return 1; 12th and 13th are class 15, subclass 0, as 001 R3 found). A scan of every stack with more than one item printed count and 8th return for 15 stacks: 5 for two potions, 20 for the other thirteen; no count above its maximum | PASSED. The 8th return of `GetItemInfo` is the maximum stack size (R5); T006 and T007 may start |
| G6 | the user dragged a full stack onto a partial stack of the same item and confirmed the expected result: the partial became full and the rest went back to the source slot | PASSED, on the user's "yes" to the expected outcome; the counts were not itemised. Dropping the larger stack on the smaller one acts as a swap of counts (R3) |
| G7 | `GetItemFamily` is **nil**. `C_Container.GetContainerNumFreeSlots(1..4)` gave family 0 for all four bags (free slots 1, 0, 7, 11): the user carries no specialty bag. `C_Item.GetItemFamily` is a function: `0` for item 8623 (fits no specialty bag); for items 6265 (Soul Shard) and 2512 (Rough Arrow) `nil nil` on the first call and `4 1` on the second | PASSED with a change: the family comes from `C_Item.GetItemFamily`, the global does not exist here (R10 corrected). A nil answer for an item that is not loaded yet means "do not stow it in this run", as R10 already says. NOT TESTED: dragging an accepted item into a specialty bag by hand, and a real stow, because no specialty bag was available; a refused move is skipped at run time (R10, R13) |
| G8 | `[item link] item 8623 [item link]`, then an empty line | PASSED. `PickupContainerItem` puts the item on the cursor and `ClearCursor()` empties it at once (R13). The user did not say how the item looked afterwards (expected: back in its slot, not greyed out); nothing wrong was reported |

Notes:

- The G5 and G8 lines were run in a form that does not depend on backpack slot 1, because the
  Bagger window shows items by category and the user cannot tell which square is which bag slot.
  `quickstart.md` §3 now carries these forms.
- G9 is not part of T003; it is needed only if the S12 timing misses 15 seconds (T036).

## Checklist results

In-game results of `quickstart.md` §4 (T035). S4 failed on the first build and passed after T038; S15b, S15c and S20 were not run.

### S1 to S6b: reported 2026-12-20

Client: WoW Forever, ruRU, addon loaded from commit `03f45b4` (`003-sort-bags-button`).

| Row | The user's report | Result |
|-----|-------------------|--------|
| S1 | "ok" | PASSED |
| S2 | "ok" | PASSED |
| S3 | "ok" | PASSED |
| S4 | the game's message «В сумки для реагентов можно ложить только реагенты» (only reagents can be put into reagent bags); "nothing moves" | FAILED, cause not confirmed. Nothing moved, as expected, but the click made the sorter try a move that the game refused. See below |
| S5 | "ok" | PASSED |
| S6 | "ok" | PASSED |
| S6a | "ok" | PASSED |
| S6b | "it stays in the end of items list" | Read as PASSED, to be confirmed by the user: after a sort the first free slot follows the last item, so a new item lands at the end, and the window did not reorder |

S4, what is known and what is not:

- The message is the client's own error for a drop into a reagent bag. The sorter therefore issued
  a pickup pair whose destination was a slot of a reagent bag, for an item that bag does not take.
- The user carries a reagent bag. Gate G7 looked at bags 1 to 4 only and found family 0 for all
  of them; `ns.Compat.MaxBag()` adds `NUM_REAGENTBAG_SLOTS`, so the reagent bag is most likely bag
  5, which G7 never read. NOT VERIFIED.
- Two explanations fit, and the code path differs:
  1. Bag 5 reports family 0. It is then part of the general region, a place into it is refused
     and the run ends with `SORT_STOP_STUCK`. The user did not mention a Bagger chat line.
  2. Bag 5 reports a family other than 0 and `C_Item.GetItemFamily` gives a matching bit for an
     item the client does not count as a reagent. The stow is refused, remembered for that run
     only, and tried again on the next click (R10). No Bagger message is printed in this case.
- Either way the rule "a bag accepts what its family mask says" (R10) is not enough for the
  reagent bag on this client.

S4, reading of 2026-12-20 (`/run print(NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS) for b=1,5 do print(b,
C_Container.GetContainerNumSlots(b), C_Container.GetContainerNumFreeSlots(b)) end`):

| Printed | Meaning |
|---------|---------|
| `4 1` | `NUM_BAG_SLOTS` 4, `NUM_REAGENTBAG_SLOTS` 1: bag 5 is the reagent bag |
| `1 14 7 0`, `2 14 4 0`, `3 12 8 0`, `4 12 11 0` | bags 1 to 4: slots, free slots, family 0 |
| `5 8 4 0` | the reagent bag: 8 slots, 4 free, **family 0** |

Explanation 1 is confirmed: the reagent bag reports family 0, so the sorter took its slots for
general-purpose slots. Whether Bagger printed its own chat line was not answered.

Second reading, 2026-12-20 (items in bags 0 to 4 with an item family other than 0: link, family,
17th return of `GetItemInfo`):

| Item | Family | Reagent flag |
|------|--------|--------------|
| Семя Жизни | 32 | `false` |
| Сонная пыль | 64 | `true` |
| Малая субстанция Пустоты | 64 | `true` |
| Великая субстанция Пустоты | 64 | `true` |
| Рунический золотой жезл | 64 | `false` |
| Пыль провидения (two stacks) | 64 | `true` |

The reagent flag exists on the client and differs from the item family, so the reagent bag goes
by the flag (R10, amended).

Fix: T038, merged into `003-sort-bags-button` on 2026-12-20 (unit-tested only). S4 and S15 to
S15c are to be re-run on that build; S4 stays FAILED until then.

### S7 to S21: reported 2026-12-20

Same client and commit as above.

| Row | The user's report | Result |
|-----|-------------------|--------|
| S7, S8, S9 | "ok" | PASSED |
| S10, S10a, S10b | "ok" | PASSED |
| S11 | "ok" | PASSED |
| S12 | "ok" | PASSED WITHOUT NUMBERS: the three times, the latency and the stutter remark were not given, so SC-003 (15 seconds) rests on the user's "ok". T036 is not triggered |
| S13, S14 | "ok" | PASSED |
| S15, S15a, S15b, S15c | "skip" | NOT RUN. The S4 message shows that a reagent bag is carried, so these rows can be run; they are due after the S4 fix |
| S16, S17, S18 | "ok" | PASSED |
| S19 | `Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true HasPickup=true HasItemFamily=true` | PASSED: `HasPickup` and `HasItemFamily` are both true |
| S20 | "skip for now" | NOT RUN (enUS client) |
| S21 | "ok" | PASSED |

Other lines of the S19 `/bagger debug` output: `client 1.60.1 (build 71542, Dec 16 2026),
interface 16001`; `keyring bag: -1, slots: 8`; `hooks missing on this build: ToggleKeyRing`;
`empty slot art: bags-item-slot64`; `last full refresh: 3.24 ms`.

- The build is 71542 (Dec 16 2026). `CLAUDE.md` and constitution Principle I record build 71427
  (Dec 10 2026): the client was updated after the gates G1 to G8 were run. The interface number
  is unchanged (16001). The recorded build is not amended here (`/speckit-constitution`).

Open after this report: S4 (failed, needs the reagent-bag readings), S15 to S15c (after the S4
fix), S20 (skipped), the S12 numbers, and the user's confirmation of S6b.

### Re-run after T038: reported 2026-12-20

Client as above, addon loaded from commit `37f2177` (`003-sort-bags-button` with T038).

| Row | The user's report | Result |
|-----|-------------------|--------|
| S4 | "ok" | PASSED (was FAILED on `03f45b4`) |
| S15 | "ok" | PASSED, with the reagent bag as the specialty bag: the first stow seen in game |
| S15a | "ok" | PASSED, with the reagent bag full |
| S15b, S15c | not reported | NOT RUN: they need a specialty bag in a middle bag slot; the reagent bag is always the last bag. Unit-tested only (T028, T030) |

Still not run or not confirmed: S15b, S15c, S20 (enUS), the S12 numbers, the user's confirmation
of S6b. No family bag (quiver, soul bag, profession bag) was carried in any run, so stowing by
item family is unit-tested only.

Decision, 2026-12-20: the user closed T035 with S15b, S15c and S20 recorded as not run, S12
without measured times and S6b as read above.

### S12 and the batch size (T036): not needed, 2026-12-20

S12 did not miss 15 seconds: the user reported "ok". No times, latency or stutter remark were
given, so there are no measured numbers to record. Gate G9 was not run, `ns.Sort.BATCH` stays 1
and the Complexity Tracking row of `plan.md` is unchanged.
