# Research: Specialty Bags as Separate Sections

Feature: [spec.md](./spec.md) | Plan: [plan.md](./plan.md)

Everything below was read from the code on branch `006-separate-specialty-bags` (base `main` at
`4bada9b`) and from the in-game readings recorded in `specs/001-*/research.md` and
`specs/003-*/research.md`. Nothing here was run on the client; open client facts are the gates
G1 to G3 in [quickstart.md](./quickstart.md) §3.

## What the code does today

- `Inventory.ScanBag` (Inventory.lua) sets on every slot record `specialty`, `family` (the bag's
  family bit mask from `ns.Compat.GetBagFamily`), `keyring` and `reagentBag`
  (`ns.Compat.IsReagentBag`). A bag is a specialty bag when it is the keyring, its family is not 0,
  or it is the reagent bag (001 R13, 003 T038). This feature keeps that rule (FR-018).
- `Layout.Group` (Logic/Layout.lua) puts occupied specialty slots into their category section
  after the general slots of that category (003 R14 / FR-007d) and empty specialty slots at the end
  of `EMPTY` (001 FR-014). Keyring slots already leave both and form the last section, `KEYRING`,
  marked `block = true` (002).
- `Layout.Compute` starts every `block` section on a new row with `groupGap` above it in both
  display modes; `Layout.ColumnsFor(total, separate, blockSlots)` accounts for exactly one block.
- `UI/Frame.lua` `layoutAll` walks the sections in order; it does not look at section keys, so
  extra block sections need no change there for placement.
- `UI/Legend.lua` builds its rows once: category swatches, the dimmed "specialty slot" swatch, and
  a text-only "Keyring" row shown or hidden on each `Toggle`.
- `Logic/Sort.lua` and `Sorter.lua` never call `Layout.Group`; the sort reads slot records
  (`family`, `reagentBag`, `keyring`) directly. Changing the window's sections cannot change a move
  (FR-015).
- `Inventory:FreeAndTotal` counts non-specialty slots only; `ItemButtons` dims by `rec.specialty`.
  Neither depends on sections (FR-010).

## R1 - How a bag's kind is told (FR-009a, FR-018)

- **Decision**: The kind comes from numbers the scan already has: first the reagent-bag test
  (`rec.reagentBag`, i.e. `ns.Compat.IsReagentBag(bag)`, because the reagent bag reports family 0
  on this client: 003 research S4 reading `5 8 4 0`), then the bag's family bit mask (`rec.family`,
  from `GetContainerNumFreeSlots`' second return through `ns.Compat.GetBagFamily`). The mask is
  mapped to a kind by a fixed table of bits (R2), checked in table order; the first bit present in
  the mask wins. A specialty bag that matches no entry is kind `GENERIC` ("Specialty bag"). The
  mapping is pure logic in a new `Logic/BagKinds.lua`.
- **Rationale**: No new client call: `family` and `reagentBag` are already read on every scan, are
  numbers/IDs (never localized text), and are available at once (no item cache). The bit values are
  the ones `C_Item.GetItemFamily` already returned on this client for items (Soul Shard 4, Rough
  Arrow 1: 003 gate G7), so the client uses the standard family bits.
- **Alternatives considered**:
  - Item class/subclass of the equipped bag item (`GetInventoryItemLink("player",
    ContainerIDToInventoryID(bag))` + `GetItemInfo`): a second source of truth, needs two more API
    calls through `ns.Compat`, and the bag item can be uncached at login (`GetItemInfoInstant` does
    not exist here: `HasInstantInfo=false`), so the legend could show "Specialty bag" first and change
    later. Kept only as a diagnostic in gate G1 to cross-check the family bits.
  - The bag's item name or the subclass name: forbidden (FR-009a, Principle I, client is ruRU).

## R2 - The table of kinds (FR-009a, FR-009b)

- **Decision** (final, after gates G1-G3; T012): a kind has a row only when G2 shows the client has
  it and its family bit was confirmed (the player's choice: the rule is applied strictly, FR-009b).
  `REAGENT` and `GENERIC` have no bit.

  | Order | Bit | Kind | enUS | ruRU | Confirmed by |
  |-------|-----|------|------|------|--------------|
  | - | (bag ID) | `REAGENT` | Reagent bag | Сумка с реагентами | G1 (bag 5), G2 (1/11); 003 S4/S15 |
  | 1 | 1 | `QUIVER` | Quiver | Колчан | G2 (11/2); bit: 003 G7 (item bit 1; sample 2101 was `nil` in G3) |
  | 2 | 2 | `AMMO` | Ammo pouch | Подсумок | G2 (11/3); bit: G3 |
  | 3 | 4 | `SOUL` | Soul bag | Сумка душ | G2 (1/1); bit: G3, 003 G7 |
  | 4 | 64 | `ENCHANTING` | Enchanting bag | Сумка зачаровывателя | G2 (1/3); bit: G3 |
  | - | none | `GENERIC` | Specialty bag | Специальная сумка | fallback |

  Bags that have no row are still shown as their own block; their legend entry reads "Specialty
  bag":

  | Bag | Why no row |
  |-----|------------|
  | herb (1/2), engineering (1/4), mining (1/6), leatherworking (1/7) | In G2, but the client does not know the G3 sample bag and none was carried in G1: bit not confirmed |
  | tackle box (1/9), cooking bag (1/10) | In G2, but there is no sample bag ID and none was carried in G1: bit not confirmed |
  | accessory bag, "Сумка для аксессуаров" (1/12) | In G2, but no family bit is known for it and none was carried in G1 |
  | gem bag, inscription bag | Not in G2: the client has no such kind |

  Bit 256 is the keyring's item family; the keyring is not a specialty-bag block (it keeps
  `KEYRING`), so it has no row.
- **Rationale**: FR-009b wants the table to match the client. A missing row costs only the specific
  name (the block is shown as any other), and a row can be added once a bag of that kind shows its
  bit. The names are Bagger's own locale texts; the ruRU ones are worded as the client's subclass
  names (G2). The player can ask for different wording when reading the legend (Q4).
- **Alternatives considered**: hard-coding only the reagent bag (fails US2 and FR-009b); reading the
  names from `GetItemSubClassInfo` (localized text, FR-009a forbids it).

## R3 - Specialty-bag blocks in `Layout.Group` (FR-001..FR-008, FR-012, FR-013, FR-016)

- **Decision**: A slot with `specialty == true` and `keyring ~= true` (and not pinned) goes to the
  block of its bag: one section per bag, `{ key = "SPECIALTY_BAG", bag = <bag ID>, kind = <kind
  key>, visible = true, block = true, slots = items then empty slots }`, each part in input order
  (slot order, since `Inventory:OrderedSlots` is bag then slot ascending). The blocks come after
  `EMPTY` and before `KEYRING`, in the order their bags first appear in the input (bag order,
  FR-005). Pinned slots are taken out first, as today (FR-012). A block is omitted when it has no
  slots (only possible when all its slots are pinned). Category sections and `EMPTY` then hold
  non-specialty slots only; the 003 "general first, then specialty" split inside a category and the
  001 "specialty empties after general ones" split in `EMPTY` are removed (spec Assumptions).
  `kind` is the slot record's `bagKind` (R1), `"GENERIC"` when missing.
- **Rationale**: Reuses the 002 block mechanism, which already gives identical placement in both
  modes (FR-008) and the keyring's gap (FR-003). Without specialty slots in the input the output is
  exactly the pre-feature output (FR-013, SC-005), because no specialty slot then reaches the code
  paths being removed.
- **Alternatives considered**: one shared block for all specialty bags (out of scope, spec);
  a block per kind (two soul bags must be two blocks: spec edge case).

## R4 - Window size with several blocks (`Layout.ColumnsFor`, `Layout.Compute`)

- **Decision**: `ColumnsFor`'s third argument accepts a list of block sizes as well as a single
  number (a number `b` means `{ b }`; nil or 0 means no block). Worst-case height with blocks:
  the non-block part as today, plus for each block `ceil(b_i / columns)` rows and one more group.
  `Compute` passes the list of visible block-section sizes. With zero or one block the result is
  the current one (existing tests keep passing).
- **Rationale**: The current formula assumes one block; with reagent bag + keyring it would
  underestimate height by one gap and the rounding of one block, and the window could exceed
  `maxHeight` before scaling kicks in. Keeping the number form keeps the 002 contract.
- **Alternatives considered**: summing all block slots into one number (wrong rounding: two blocks
  of 1 slot need 2 rows, not 1).

## R5 - Legend entries (FR-009, SC-004)

- **Decision**: `Legend.Rows(categories, hasKeyring, bagKinds)` gains an optional list of kind keys
  (block order); it adds one text-only row `{ key = "SPECIALTY_BAG", labelKey = <BAG_KIND_*> }` per
  kind before the `KEYRING` row. The panel keeps its fixed rows (categories, specialty-slot swatch)
  and lays out, after them, a small pool of text rows (one font string per carried bag at most,
  reused; never more than `ns.Compat.MaxBag()`), then the keyring row. A new
  `Legend:SetBagKinds(kinds)` stores the list and, if the panel exists, re-lays the text rows and
  the panel height. `UI/Frame.lua` `layoutAll` calls it with `ns.Layout.BlockKinds(sections)` after
  placing the buttons, so the legend changes exactly when the blocks change (also after a combat
  deferral, FR-014). `Toggle` keeps re-evaluating the keyring row as today.
- **Rationale**: The legend is a plain non-secure frame, but tying its update to the layout pass
  keeps "an entry present only while its block is" true even during combat, when the layout itself
  waits. Pooled font strings respect Principle IV.
- **Alternatives considered**: building the entries only in `Toggle` (an open legend would go stale
  when a bag is swapped: fails FR-014); reading `ns.Inventory` from the legend (duplicates the
  grouping rule).

## R6 - Events and refresh (FR-014)

- **Decision**: No new event. A bag equipped, removed or swapped fires `BAG_UPDATE` for its bag ID
  and is rescanned by the existing `Flush`; `ScanBag` re-derives `family`, `reagentBag` and now
  `bagKind` on every scan, and drops records past the bag's size, so the next `layoutAll` builds the
  new blocks and releases the old buttons (001 US1-5 path). In combat the re-layout waits for
  `PLAYER_REGEN_ENABLED` while buttons keep working (001 FR-014a).
- **Rationale**: Same path the keyring and bag swaps use today. Checked in game by row B9.

## R7 - Sort, footer and dimming are untouched (FR-010, FR-015, SC-006)

- **Decision**: No change to `Logic/Sort.lua`, `Sorter.lua`, `Inventory:FreeAndTotal`, or
  `UI/ItemButtons.lua`. The new field `bagKind` is display-only.
- **Rationale**: Shown above (none of them reads sections). Existing sort and inventory specs must
  pass unchanged; that is the regression check for SC-006 offline.

## R8 - Tests that change meaning

With this feature specialty slots no longer reach the category sections or `EMPTY`, so every
`tests/unit/layout_spec.lua` case that feeds `specialty = true` slots (without `keyring = true`)
into `Layout.Group` and expects them there changes meaning. Read against the code: about 20 cases
fail under the new rule. Cases without specialty slots must still pass as they are (FR-013).

| Where in `layout_spec.lua` | What to do |
|----------------------------|------------|
| 001 `describe("Group")` and `describe("Group by category")`: cases on specialty empties in `EMPTY` ("puts general-purpose empty slots first, then specialty...", "keeps a specialty-only EMPTY section visible", "keeps EMPTY when only specialty slots are empty", "lists general-purpose empty slots before specialty ones...") | Rewrite to expect the specialty slots in a `SPECIALTY_BAG` block (and no `EMPTY` when only specialty slots are empty) |
| 001 `describe("pinned items")`, "pins a Hearthstone in a specialty bag or the keyring too" | Keep the pin assertion; the rest of the specialty bag's slots now form a block |
| 001 `describe("keyring slots")` (the whole describe, line ~667): it models the keyring as bag -1 with `specialty = true` and no `keyring` flag | Delete: superseded by the 002 `describe("Group keyring section (002)")`, which uses `keyring = true` |
| 002 `describe("Group keyring section (002)")`, case "keeps keyring slots out of EMPTY and the category sections" | Expect `EMPTY` = `{ "0:2" }` plus a `SPECIALTY_BAG` block `{ "1:1" }` before `KEYRING` |
| 002 `describe("no keyring slots: 001 regression (002)")`, "Group yields only the 001 sections, none a block, whether keyring is nil or false" | Make bag 1's empty slot `specialty = false` in the fixture, so the case keeps testing the 001 shape |
| 003 `describe("Group: general-purpose slots before specialty slots (003)")` (whole describe) | Replace with block cases: same fixtures, specialty slots in their bag's block, bag order, also with the specialty bag in a middle bag slot; keep the two "no specialty bag" / "specialty bag last" plain-order cases where they still hold |

The task list is for `/speckit-tasks`; nothing is edited in this phase.

## Open questions for the player (gates, not blockers)

1. G1: which bags are carried, their family and whether bag 5 is the reagent bag (expected
   `5 ... 0`, as in 003).
2. G2: which container subclasses the client has (decides the rows of R2 kept for FR-009b).
3. G3: the family bits of sample bags of each kind (confirms the bit column of R2).
4. Wording: the enUS/ruRU short names in R2 are Bagger's choice; the player may reword them.

## Gate results

Run by the player on the WoW Forever client (ruRU), 2026-12-22.

### G1 - Carried bags (T001)

| Bag | Family | Item | Class | Subclass |
|-----|--------|------|-------|----------|
| 1 | 0 | Сума из мягкой кожи | 1 | 0 |
| 2 | 0 | Сумка из шкуры тролля | 1 | 0 |
| 3 | 0 | Зеленая шелковая сума | 1 | 0 |
| 4 | 0 | Зеленая шелковая сума | 1 | 0 |
| 5 | 0 | Шерстяная сумка с реагентами | 1 | 11 |

Bag 5 is the reagent bag and reports family 0, as in 003. No other specialty bag was carried, so G1
shows no family bit.

### G2 - Bag kinds this client has (T002)

| Class | Subclass | Client name | R2 kind |
|-------|----------|-------------|---------|
| 1 | 0 | Сумка | ordinary bag |
| 1 | 1 | Сумка душ | `SOUL` |
| 1 | 2 | Сумка травника | `HERB` |
| 1 | 3 | Сумка зачаровывателя | `ENCHANTING` |
| 1 | 4 | Сумка инженера | `ENGINEERING` |
| 1 | 6 | Сумка шахтера | `MINING` |
| 1 | 7 | Сумка кожевника | `LEATHERWORKING` |
| 1 | 9 | Ящик для рыболовных снастей | `FISHING` |
| 1 | 10 | Сумка для продуктов | `COOKING` |
| 1 | 11 | Сумка с реагентами | `REAGENT` |
| 1 | 12 | Сумка для аксессуаров | not in R2 |
| 11 | 2 | Колчан | `QUIVER` |
| 11 | 3 | Подсумок | `AMMO` |

Class 11 subclasses 0 and 1 are named `Quiver(OBSOLETE)`. The other numbers have no name. The client
has no gem bag and no inscription bag subclass.

### G3 - Family bits of sample bags (T003)

Two runs with the same output.

| Sample | Kind | Expected | Result |
|--------|------|----------|--------|
| 2101 | `QUIVER` | 1 | nil |
| 2102 | `AMMO` | 2 | 2 |
| 21340 | `SOUL` | 4 | 4 |
| 22250 | `HERB` | 32 | nil |
| 22246 | `ENCHANTING` | 64 | 64 |
| 23774 | `ENGINEERING` | 128 | nil |
| 24270 | `GEM` | 512 | nil |
| 29540 | `MINING` | 1024 | nil |
| 34482 | `LEATHERWORKING` | 8 | nil |
| 39489 | `INSCRIPTION` | 16 | nil |

Every bag the client knows reports the standard bit. `nil` means the client does not know that item.

### Sort before the update (T004)

Version 0.2.2 (commit 4bada9b), 2026-12-22, two screenshots of the Bagger window (not of single
bags, so they show the order inside Bagger's category groups, not each slot's bag).

| | Before Sort | After Sort |
|---|---|---|
| Footer (free/total, ordinary bags) | 29/68 | 30/68 |
| Items shown, keyring apart | 46 | 46 |
| Empty cells shown, keyring apart | 30 | 30 |

So before the sort one specialty slot was empty and one item more sat in ordinary bags; the sort
moved one item into the reagent bag and filled it. Stack sizes read on screen after the sort, in
window order: 3, 5, 12, 11, 18, 19, 20, 3, 2, 4, 5, 20, 2, 16, 10, 20, 11, 6, plus a stack of 2 in
the second row. For B14: pressing Sort on the new build with these bags untouched should move
nothing and leave 30/68.

## Checklist results

Run by the player on the WoW Forever client (ruRU), 2026-12-22. Rows of quickstart §4.

| Row | Result | Note |
|-----|--------|------|
| B1 | passed | |
| B2-B4 | passed | Screenshots, "separate groups" off and on |
| B5 | passed | Items moved in and out of the reagent bag showed in the right place |
| B6, B7 | passed | Legend line and footer, screenshots |
| B8 | passed | |
| B9 | failed, then passed | The 8 slots stayed after unequipping, though `GetContainerNumSlots(5)` gave 0. Fixed by T017 |
| B10, B11 | passed | |
| B12 | passed | Full and empty block both seen |
| B13 | passed | |
| B14 | passed | Same footer and items as the T004 record; a further Sort moved nothing |
| B15 | passed | |
| B16, B17 | skipped | The player has no other specialty bag; unit tests only |
| B18 | passed | |
| B19 | skipped | No enUS client available |
| B20 | passed | |

Seen during B9, not part of this feature: the window closes when a bag is equipped. The open/close
hooks (`Logic/Hooks.lua`) are unchanged by 006; it is being handled as a separate fix.
