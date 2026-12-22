# Research: Item Slot Redesign

Inputs: [spec.md](./spec.md), the constitution, the current code (`UI/ItemButtons.lua`,
`Inventory.lua`, `Compat.lua`, `Logic/Theme.lua`, `UI/Skin.lua`), and what earlier features verified
on this client.

Nothing here was run in the game. Every statement about client art is a candidate until its gate in
[quickstart.md](./quickstart.md) §3 is run. No gate blocks the feature: each one chooses between
client art and a plain version that always renders, or supplies a number.

## Starting point

Known from earlier features, with the source:

- The slot background already is client art: `/bagger debug` prints
  `empty slot art: bags-item-slot64` (001 research, 2026-12-18). Whether the client's own bags use
  that atlas, and whether it has a border drawn in, was never checked.
- The template's own "blue frame" appeared on some slots only, so 001 (issue #158) cleared the
  normal texture and drew the present 1 px line. The source of the blue frame is not known.
- The slot template has no named `Count` or icon; a listing by region *name* found only `Cooldown`
  and `IconQuestTexture`, plus 11 unnamed textures (001 research). 001 concludes that there is no
  `IconBorder`. A listing by name cannot show a region stored as a field, so gate G2a checks it.
- **Consequence**: `setQuality` colours `button.IconBorder` and returns when it is missing. If
  001 is right, no slot shows a quality colour today. FR-008 therefore needs a texture of our own.

## R1 - One look per piece, chosen once (spec FR-011)

- **Decision**: A pure module `ns.SlotLook` (`Logic/SlotLook.lua`) holds an ordered candidate list
  per piece (`background`, `border`, `quality`) and `SlotLook.Choose(exists)`. The result has one
  entry per piece: an art record, or `plain`. `UI/ItemButtons.lua` calls it once, when the first
  button is drawn, and keeps the result for the session. If applying a chosen art raises an error,
  that piece alone becomes `plain` for the rest of the session.
- **Rationale**: Same pattern as 004 (pure decision, existence check in `Compat`, drop on failure),
  but per piece and not per tier: FR-011 asks for independent fallbacks, and the pieces do not have
  to join at corners as the window border does. `exists` is a parameter, so busted tests the choice.
- **Alternatives considered**:
  - *Extend `Logic/Theme.lua`.* Rejected: its tier is one value for whole frames; per-piece slot
    choices would share nothing with it except the file.
  - *Keep the choice in `UI/ItemButtons.lua`, as `applyArt` does today.* Rejected: it is mixed with
    texture calls and calls `C_Texture` outside `Compat`.

## R2 - Finding out whether art exists (Principle I)

- **Decision**: `ns.Compat.HasArt(art)`:
  - atlas: the existing `Compat.HasAtlas`;
  - file: `GetFileIDFromPath(path)` when the client has that function (true for a number above 0);
    without it, `true`.
  Because the last case is a blind yes, a **file** goes into a candidate list only after gates G1b
  and G3 or G4 have shown it on this client.
- **Rationale**: 003 R7 states that a missing path cannot be noticed by setting it; the present code
  assumes the opposite (`GetTexture() ~= nil`). G1b settles it with a path that does not exist.
- **What G1b decides**: if `GetFileIDFromPath` is missing but `GetTexture()` is `nil` for the bad
  path only, `HasArt` uses that instead of the blind yes. If neither tells them apart, the blind
  yes stays, and the fallback for files is decided by the gates and not at run time (the same
  answer as 003 R7 for its broom icon).

## R3 - Slot background (spec FR-001, FR-004)

- **Decision**: First candidate: atlas `bags-item-slot64`, filling the slot. The four file paths of
  today's list are dropped unless a gate confirms one. Plain: the dark square used today
  (0.05, 0.05, 0.07, 0.9). The background is on every slot, under the icon.
- **What G2 and G3 decide**: G2 prints the art of the client's own empty bag slot. If it is another
  atlas or file, that one becomes the first candidate and `bags-item-slot64` the second.
- **Alternatives considered**: the template's own background region (rejected: not present in the
  same form on every slot, the reason for 001's issue #158).

## R4 - Slot border (spec FR-002, FR-003, FR-005)

- **Decision**: One texture of our own per slot on the `BORDER` layer, between background and icon,
  with one of three outcomes:

  | Outcome | When | Drawn |
  |---------|------|-------|
  | `shared` | the chosen background art has the client's slot border drawn in (`bordered = true`) | nothing extra; the 2-unit gap between slot edge and icon shows it, on filled slots too |
  | art | separate border art was confirmed | that texture, placed with the numbers of G3 |
  | `plain` | neither | today's four 1-unit lines, same colour |

  Candidate for separate art: the file `Interface\Buttons\UI-Quickslot2`, a 64-unit image made for a
  37-unit button, centred 1 unit lower. The addon's lines are created only in the `plain`
  outcome, so two frames can never be seen together. `bordered` takes effect only when that
  background is the one in use; if the background falls back, the border makes its own choice.
- **Starting value until G3 is run**: `plain`, and `bordered` unset. Nothing is claimed unseen.
- **Fit**: an art record has `reach`, how far its *visible* part goes beyond the slot's edge.
  It must be at most 1 unit, half the gap between slots, so neighbours never touch (edge case "art
  that does not fit"). Transparent margins do not count. A unit test checks it for every record.
- **Alternatives considered**:
  - *Give the template its normal texture back.* Rejected: it is the art that was inconsistent
    between slots, and the template may change it on its own updates.
  - *Draw the border above the icon.* Not chosen: the spec's layer list puts it below. If G3 shows
    that the client's border must overlap the icon to look right, report it; that is a spec change.

## R5 - Quality mark (spec FR-006 to FR-010)

- **Decision**: One texture of our own per slot, `OVERLAY` sub-level 4: above the icon, below the
  category brackets (5), the dimming (6) and the count (7). The order of the others is unchanged.
  It is created the first time a slot needs it and then shown, recoloured or hidden.
  - Candidate art: the file `Interface\Common\WhiteIconFrame` (a border, tinted with the vertex
    colour), then the atlas `bags-glow-white` (a glow, tinted the same way).
  - Plain: four lines in the quality colour, 2 units thick. They fill the gap between slot edge and
    icon, so they cover the plain border and not the icon.
  - The template's `IconBorder`, if G2a finds one, is added to the suppressed template art. Then
    every slot has the same single mark (FR-008).
- **What the gates decide**: G2 shows which art the client uses on an uncommon item, G4 how it looks
  at 37 units and beside the brackets. The winner becomes the first candidate.
- **Alternatives considered**:
  - *`SetItemButtonQuality`* (exists, 001 research R7). Rejected: it works on the template's own
    `IconBorder`, and the count helper of the same family already failed on this template.
  - *Keep colouring `IconBorder`.* Rejected: FR-008 forbids depending on it.
- **Collision with the brackets**: the brackets are 6-unit angles in two corners, drawn on top; the
  mark runs all round. Shape and place differ even when both are green (edge case).

## R6 - Threshold and colour (spec FR-006, FR-007, edge case "qualities above epic")

- **Decision**: `SlotLook.QualityColor(quality, sources)`, pure. It returns r, g, b, or nil when
  the quality is not a number, is below `SlotLook.MIN_QUALITY` (2, uncommon), or has no colour in any
  source. `sources` comes from `ns.Compat.QualityColorSources()`: the client's tables
  `BAG_ITEM_QUALITY_COLORS`, then `ITEM_QUALITY_COLORS`, those that exist. The list is fetched once
  per session; it holds references to the client's tables, not copies.
- **Rationale**: Numeric quality only, so ruRU and enUS behave the same (FR-017). No upper limit in
  the code: a quality above epic is coloured exactly when the client has a colour for it.
- **VERIFY IN-GAME**: G4c prints both tables. If they differ, the colour G2 prints for the client's
  own slot decides the order.
- **Spec assumption at risk**: the client may mark common items too. G2 includes a common item. If
  it has a mark, FR-007 still wins; the difference is reported to the user and not built.
- **Outcome (2026-12-22)**: the client does mark common items (Gate results, T002), and the user
  chose to follow it. `MIN_QUALITY` is 1; spec FR-006, FR-007 and SC-002 were changed with T021.

## R7 - Quality that arrives late (spec FR-009, edge case "not known yet")

- **Finding**: `Inventory.OnItemInfo` re-reads a pending slot when its data arrives, but asks for a
  redraw only if the *category* changed. An item that was Miscellaneous while pending and stays
  Miscellaneous would get its quality in `rec.facts` and not on the screen.
- **Decision**: `OnItemInfo` also (a) re-reads occupied slots of that item whose `facts.quality` is
  nil, and (b) calls the existing cosmetic `UI:RefreshButtons` for every slot it re-read. The
  re-layout rule does not change.
- **Rationale**: The smallest change that meets the edge case. `RefreshButtons` touches textures
  only and already runs in combat for locks and cooldowns.

## R8 - Highlights (spec FR-005)

- **Decision**: The template's hover and pressed textures stay. G5 prints their art and size. If
  the hover highlight is not the slot's size, `createButton` anchors it to the slot once
  (`SetAllPoints`); otherwise no code.
- **Known limit**: the pressed texture is probably below Bagger's icon (`ARTWORK` 7), so on filled
  slots it may show only at the edge. That is today's behaviour and stays; V5 records it.

## R9 - Combat, taint, performance (Principles II, IV)

- Only textures of the slot buttons are created, shown, hidden and coloured, as today. Nothing on a
  button is moved, resized, shown or hidden; no hook is added (the existing `OnShow` hook is kept).
- Per slot: 1 background, at most 1 border (4 lines in `plain`) and at most 1 quality texture (4
  in `plain`), all lazily. With client art that is fewer textures than today.
- A refresh allocates nothing new per slot: the look and the colour sources are cached once.

## R10 - Diagnostics (spec FR-012)

- **Decision**: `/bagger debug` replaces `empty slot art: ...` by three lines, `slot background:`,
  `slot border:` and `slot quality:`, each with `client art (<name>)` or `plain`; a shared border
  reads `client art (part of <name>)`. The `slot frame:` line keeps the normal-texture part, which
  still traces a template frame that comes back, and says `Bagger lines shown` for the plain border.

## R11 - Effect on earlier documents

- 001 `contracts/ui-window.md` § Item button: a note that 005 amends the frame and the quality
  border. 001 `quickstart.md` §3: a note on the changed debug lines. The numbered checklists of
  001 to 004 are not edited (SC-004).
- `README.md`: the "same Bagger-drawn frame" sentence and the `/bagger debug` description.
- No change to `BaggerDB`, locale tables, `Logic/Layout.lua`, `Logic/Theme.lua`, the legend.

## Open items resolved by gates

| Gate | Question | Decides | If the answer is no, or the gate is not run |
|------|----------|---------|----------------------------------------------|
| G1a | Which candidate atlases exist? | Which atlases may be listed | Not listed |
| G1b | Which files exist, and what reveals a missing one? | The check in `Compat.HasArt`; which files may be listed | Files not listed |
| G2a | Does the template have `IconBorder` or other art as fields? | Additions to the suppressed art | Nothing added beyond `IconBorder`, which is harmless if absent |
| G2b | What do the client's own slots use (empty, common, uncommon)? | First candidate of each piece; confirms the threshold | Candidates above, in their order |
| G3 | Is the border part of the background, or separate, and at what size? | `bordered`, or the border record's numbers | Border is `plain` |
| G4 | Which quality art matches; which colour table? | Quality candidate order, its numbers, source order | Quality is `plain`; order of R6 |
| G5 | Are the highlights the slot's size? | Whether `createButton` anchors the highlight | Highlight untouched |

## Gate results

Run by the user in game on 2026-12-22, client 1.60.1 (build 71542), ruRU. Printed lines are as
pasted; what was read from a screenshot is marked as such.

### T001 - Gate G1: which art exists

G1a, atlases (name, width, height):

```text
bags-item-slot64 64 64
bags-glow-white 39 39
bags-glow-green 39 39
bags-glow-blue 39 39
bags-glow-purple 39 39
```

G1b, files (path, result of `SetTexture`, `GetTexture()`, `GetFileIDFromPath`):

```text
Interface\Buttons\UI-Quickslot2 true 130841 130841
Interface\Common\WhiteIconFrame true 651080 651080
Interface\Bad\Nope true nil nil
```

Decides:

- All five atlases exist and may be listed.
- Both files exist and may be listed: `Interface\Buttons\UI-Quickslot2` (file 130841) and
  `Interface\Common\WhiteIconFrame` (file 651080).
- A missing file: `SetTexture` returns `true` all the same, so its result says nothing.
  `GetFileIDFromPath` exists and gives nil for the missing file, as does `GetTexture()`.
  `Compat.HasArt` already asks `GetFileIDFromPath`: no change to it (T015).

### T002 - Gate G2: what the client's own slots use

G2a, the fields of `ContainerFrameItemButtonTemplate` that are regions or frames:

```text
BattlepayItemTexture Texture 902180
flashAnim AnimationGroup nil
newitemglowAnim AnimationGroup nil
UpgradeIcon Texture bags-greenarrow
EmptyBagIcon Texture nil
NewItemTexture Texture bags-glow-green
Cooldown Cooldown nil
Highlight Texture 902180
JunkIcon Texture bags-junkcoin
BagIndicator Texture 902180
flash Texture bags-glow-flash
AugmentBorderAnim AnimationGroup nil
AugmentBorderAnimTexture Texture GearEnchant_IconBorder
ExtendedSlot Texture 130841
IconQuestTexture Texture nil
```

- The template has **no `IconBorder` field**. Version 0.2.1, which only coloured that field,
  showed no quality colour on any slot ("Starting point" is confirmed).
- Art fields that `DECORATIVE_FIELDS` of `UI/ItemButtons.lua` does not hide yet: `EmptyBagIcon`,
  `IconQuestTexture`, `AugmentBorderAnimTexture` (for T021).

G2b, slots of the client's own bags, Bagger switched off. The quickstart helper failed three times:
this client has no `GetMouseFocus`; the slot buttons have no global names (`ContainerFrameNItemM`
is nil); walking all frames stops at nameplates ("Can't measure restricted regions"). The slots are
in `ContainerFrameN.Items` and were addressed by window and slot ID (`GetID()`). Each line: layer,
sublevel, atlas or file ID, width, height, alpha, vertex colour r g b a. First line: window, slot,
name, width, `IsMouseOver()`.

Backpack slot 2, an uncommon item, with a gold frame in the screenshot:

```text
1 2 nil 37.000015258789 false
BORDER 0 2922105 37 37 1 1 1 1 1
BORDER 0 132836 37 37 1 1 1 1 1
OVERLAY 0 651080 37 37 1 0.082352943718433 0.70196080207825 0 1
ARTWORK 0 130841 64 63 1 1 1 1 1
HIGHLIGHT 0 130718 37 37 1 1 1 1 1
OVERLAY 2 368363 37 37 1 1 1 1 1
OVERLAY 2 bags-glow-flash 89 89 0 1 1 1 0
```

Backpack slot 9, a common item, with a gold frame:

```text
1 9 nil 37.000015258789 false
BORDER 0 2922105 37 37 1 1 1 1 1
BORDER 0 134430 37 37 1 1 1 1 1
OVERLAY 0 651080 37 36 1 0.65882354974747 0.65882354974747 0.65882354974747 1
ARTWORK 0 130841 64 63 1 1 1 1 1
HIGHLIGHT 0 130718 37 37 1 1 1 1 1
OVERLAY 2 368363 37 37 1 1 1 1 1
OVERLAY 2 bags-glow-flash 89 90 0 1 1 1 0
```

Backpack slot 16, empty:

```text
1 16 nil 37.000015258789 false
BORDER 0 2922105 37 37 1 1 1 1 1
BORDER 0 bags-item-slot64 37 37 1 1 1 1 1
ARTWORK 0 130841 64 64 1 1 1 1 1
HIGHLIGHT 0 130718 37 37 1 1 1 1 1
OVERLAY 2 bags-glow-flash 89 89 0 1 1 1 0
```

Sixth window (8-slot bag) slot 1, an uncommon item, without a gold frame:

```text
6 1 nil 37.000015258789 false
BORDER 0 2922105 37 37 1 1 1 1 1
BORDER 0 132871 37 37 1 1 1 1 1
OVERLAY 0 651080 37 37 1 0.082352943718433 0.70196080207825 0 1
ARTWORK 0 130841 64 64 1 1 1 1 1
HIGHLIGHT 0 130718 37 37 1 1 1 1 1
OVERLAY 2 bags-glow-flash 89 89 0 1 1 1 0
```

The qualities above are read from the tint, which equals `BAG_ITEM_QUALITY_COLORS` of T004; the
user did not name the items. No slot of the character window was measured.

What the client's own slots use, on a slot of 37:

| Piece | Art | Size | Layer |
|-------|-----|------|-------|
| Background, empty slot | atlas `bags-item-slot64`, in the icon's place, over file 2922105 | 37 x 37 | `BORDER` |
| Border | file 130841 = `Interface\Buttons\UI-Quickslot2` (G1b), on empty and filled slots | 64 x 64 (63 printed on two slots) | `ARTWORK` |
| Quality mark | file 651080 = `Interface\Common\WhiteIconFrame` (G1b), tinted | 37 x 37 | `OVERLAY` 0 |
| Hover highlight | file 130718 | 37 x 37 | `HIGHLIGHT` |

- The quality mark is the **border style**, not the `bags-glow-*` glow; those atlases are the
  new-item glow (`NewItemTexture`).
- File 2922105 lies under the icon of every slot. Its path is not known and no gate showed it, so
  it is not listed; `bags-item-slot64` stays the only background candidate.
- File 368363 (`OVERLAY` 2, untinted) is on the two slots with a gold frame in the screenshot and
  not on the one without: it is that gold frame. What it marks is not known. It is not a quality
  mark and Bagger does not draw it (spec Assumptions, "No new information on slots").
- **The client marks common items**, in grey (0.66). The user was told and decided on 2026-12-22
  to **follow the client**: common items get the mark, poor items none. That changes spec FR-006
  and FR-007 and research R6; the change is made with T021.

Read from the user's screenshots of the client's bags: empty slots are the dark square with the
faint bag shape and a soft dark rounded edge, without a bright frame; frames on items are gold
(most backpack items), green or blue.

### T003 - Gate G3: background and border on a test slot

The first helper line of the quickstart drew the dark panel on the default layer, above the slot
art (a black box). Run again with the panel on `BACKGROUND` sublevel -8; then G3a and G3b as
written: four slots at a pitch of 39 (slot 37, gap 2), `bags-item-slot64` at 37, the bag icon at 33
on slots 2 and 4, `UI-Quickslot2` at 64 with y = -1 on slots 3 and 4.

Read from the user's screenshot of G3b (about 250 pixels wide; the user gave no judgement of
their own):

- The background art has **no border drawn in**: the left pair is the art with soft dark edges.
  No `bordered` background.
- The right pair, with the separate border, differs from the left only by a slightly darker,
  rounder rim. On the dark body the client's border is faint, as in the client's own bags.
- The borders of slots 3 and 4 do not visibly touch or overlap at the pitch of 39, and the
  border does not cover the icon.

Numbers for T015: border file `Interface\Buttons\UI-Quickslot2`, image 64 on a slot of 37, so
`outset` 13.5; `x` 0, `y` -1 as tested; `reach` 1, the most the gap allows: the visible rim was
not measured, only seen not to touch. To be judged at full size in V2 to V4 of the checklist.

### T004 - Gate G4: quality mark and colour table

G4a and G4b (the two styles on test slots) were not run: G2b measured the client's own mark
directly. It is `Interface\Common\WhiteIconFrame` at the slot's size (37 x 37), tinted: border
style, `outset` 0, no shift, `reach` 0.

G4c (quality; r g b of `ITEM_QUALITY_COLORS`; r g b of `BAG_ITEM_QUALITY_COLORS`):

```text
0 0.61568629741669 0.61568629741669 0.61568629741669 nil nil nil
1 1 1 1 0.65882354974747 0.65882354974747 0.65882354974747
2 0.1176470592618 1 0 0.082352943718433 0.70196080207825 0
3 0 0.43921568989754 0.86666667461395 0 0.5686274766922 0.94901961088181
4 0.63921570777893 0.20784313976765 0.93333333730698 0.7843137383461 0.27058824896812 0.98039215803146
5 1 0.50196081399918 0 1 0.50196081399918 0
6 0.90196079015732 0.80000001192093 0.50196081399918 0.90196079015732 0.80000001192093 0.50196081399918
7 0 0.80000001192093 1 0 0.80000001192093 1
8 0 0.80000001192093 1 0 0.80000001192093 1
```

Decides:

- The tints G2b printed (0.082, 0.702, 0 and 0.659) are those of `BAG_ITEM_QUALITY_COLORS` for
  qualities 2 and 1. The client's bags use that table. `Compat.QualityColorSources` already puts
  it first: no change of order.
- `BAG_ITEM_QUALITY_COLORS` has no entry for poor (0); `ITEM_QUALITY_COLORS` has one. With the
  user's decision of T002 the threshold is common (1), so a poor item gets no mark from either
  table.

### T005 - Gate G5: highlight size

The quickstart line needs the mouse helper that fails on this client (T002), so a Bagger slot was
named directly (`BaggerItemButton224`, the bound button `/bagger debug` printed), Bagger on:

```text
GetHighlightTexture nil nil nil
GetPushedTexture nil nil nil
```

- Bagger's buttons have no highlight or pushed texture set through the button API. The hover
  highlight is a region of the template: G2a lists `Highlight` (file 902180), and the client's own
  slots show a `HIGHLIGHT` region of 37 x 37 (G2b).
- The user confirmed on 2026-12-22 that hovering a Bagger slot shows the highlight.

Decides for T016: nothing to anchor and no size mismatch found; no code change. That the
highlight lines up with the new border is checked in V5 of the checklist.

### T016 - Highlight: no code change

G5 (T005) found no highlight texture to anchor and no size mismatch, and the user sees the hover
highlight on Bagger's slots. `createButton` of `UI/ItemButtons.lua` is left as it is.

### T021 - Quality mark entered

- Quality list: `Interface\Common\WhiteIconFrame` at the slot's size (G1b, G2b).
- `SlotLook.MIN_QUALITY` is 1, by the user's decision of T002. A poor item has no colour in
  `BAG_ITEM_QUALITY_COLORS` and is below the threshold, so it gets no mark from either table.
- `Compat.QualityColorSources` keeps its order: `BAG_ITEM_QUALITY_COLORS` first (G4c).
- Suppressed template art: `EmptyBagIcon`, `IconQuestTexture`, `AugmentBorderAnimTexture` added
  (G2a).
- Not checked in game yet: V1 to V19 of the quickstart (T026).

### T006 - The slots before the update (2026-12-22, version 0.2.1)

The reference for V10 and V15 of quickstart §4. Sent by the user with 0.2.1 installed.

`/bagger debug` (13:52:23):

```text
Bagger client 1.60.1 (build 71542, Dec 16 2026), interface 16001
Bagger Compat: HasContainerAPI=true HasInstantInfo=false HasQuestInfo=true HasBagFamily=true HasPickup=true HasItemFamily=true
Bagger keyring bag: -1, slots: 8
Bagger hooks missing on this build: ToggleKeyRing
Bagger empty slot art: bags-item-slot64
Bagger skin: metal
Bagger slot frame: normal texture none, Bagger frame shown true (BaggerItemButton224)
Bagger last full refresh: 2.86 ms
```

- **For V15**: `last full refresh` 2.86 ms, with the footer counter at `43/68` (free/total of the
  counted slots) and 33 items in the bag slots. The inventory was not full, so V15 compares at a
  similar fill, not at a full inventory.
- **For FR-012**: the old `empty slot art:` line names `bags-item-slot64`, the atlas the background
  candidates start with, and the skin is `metal`.

Read from the screenshot (the window, 495 x 728 pixels in the image):

- **For V10**: 8 columns. Bag slots in 10 rows, the last with 4 slots (76 slots); items fill rows
  1 to 4 and the first slot of row 5 (33 items). Below a gap, the keyring row: 8 slots, 5 keys.
  Footer: `43/68` on the left, money 85 gold 32 silver 5 copper on the right.
- Every slot, empty or filled, has the thin blue-grey line; empty slots show the dark slot art
  with the faint bag shape, and the three empty keyring slots are darker than the empty bag slots.
- Category brackets are visible in the corners of filled slots, in several colours.
- No slot shows a quality colour. Which of the items are above common quality cannot be read
  from the image, so this only fits "Starting point" (0.2.1 colours a template border that this
  client probably does not have); it does not prove it. Gate G2a settles it.

The screenshot itself is not in the repository; the user has it.

## Checklist results

2026-12-22, client 1.60.1 (build 71542), ruRU, branch tip `43d4623` installed. The user ran a short
list of six rows and answered "all fine"; the look as a whole was accepted before that ("Yes, looks
right"). Rows the user did not run are marked so; none of them is counted as passed.

| # | Result | Basis |
|---|--------|-------|
| V1 | Pass | `/bagger debug` pasted by the user: `slot background: client art (bags-item-slot64)`, `slot border: client art (Interface\Buttons\UI-Quickslot2)`, `slot quality: client art (Interface\Common\WhiteIconFrame)`, `Bagger lines shown false`. No error reported. Logging out and in was not reported separately |
| V2 | Pass, by the user's eye | Look accepted by the user; in the screenshot empty slots have the client's art and soft rounded border |
| V3 | Pass, from the screenshot | Filled and empty slots have the same border; no second line |
| V4 | Pass, from the screenshot | Regular and keyring slots alike; neighbours do not touch. Specialty-bag slots not told apart in the image |
| V5 | Pass | User: hover and press, highlight lines up |
| V6 | Pass | User: poor item no frame, common item grey frame. Qualities above uncommon not reported one by one |
| V7 | Pass | User: the frame goes with a moved item; the slot it left shows none |
| V8 | Not run | |
| V9 | Not run | Brackets and frames are both visible in the screenshot |
| V10 | Partly, from the screenshots | Same columns (8), rows, order and brackets as the T006 record. Window size not compared: the screenshots are cropped differently |
| V11 | Partly, from the screenshot | Stack counts and the darker empty keyring slots as before. Cooldown and a picked-up item not checked |
| V12 | Pass | User: in combat open, close, potion, drag; no "action blocked", no error |
| V13 | Not run | |
| V14 | Pass | User: after a full restart every frame is there |
| V15 | Pass, without a number | User: fine after opening the bags five times; the `last full refresh` line was not sent. One reading right after a `/reload` was 5.43 ms (T006 on 0.2.1: 2.86 ms), with texture creation included |
| V16 | Not run | Covered offline only (SC-006 case in `tests/unit/itembuttons_spec.lua`) |
| V17 | Not run | Covered offline only (`tests/unit/slotlook_spec.lua`) |
| V18 | Not run | No enUS client |
| V19 | Not run | The checklists of 001 to 004 were not repeated |

No row failed, so no fix task was added. V2 and SC-001 are met for all three pieces: each uses the
client's art.
