# Research: Inventory Frame Redesign

Inputs: [spec.md](./spec.md), the constitution, the current code (`UI/Frame.lua`, `UI/Legend.lua`,
`UI/Money.lua`, `Logic/Layout.lua`, `Compat.lua`), and what earlier features verified on this
client (001 research R8: atlases work, `bags-item-slot64` exists; 003 gate G3: `SetNormalAtlas`
and `C_Texture.GetAtlasInfo` exist).

Nothing here was run in the game. Every statement about client art or a client function is a
candidate until its gate in [quickstart.md](./quickstart.md) §3 is run. No gate blocks the
feature: each one chooses between the game's art and a plain fallback that always renders.

> R1, R3 and R4 were written before the gates. Changed by § Gate results: the window uses
> `ButtonFrameTemplateNoPortrait` like the legend, and Bagger draws a smaller corner ring.

## R1 - Where the frame art comes from (spec FR-001, FR-002, FR-019)

- **Decision**: Two looks ("tiers"), chosen once at build time:
  - `metal`: the game's own nine-piece metal frame, applied to a decoration child of the window
    with the game's helper `NineSliceUtil.ApplyLayoutByName` and the layout the game uses for its
    portrait windows (candidate name `PortraitFrameTemplate`; for the legend, the same family
    without the portrait corner, candidate name `ButtonFrameTemplateNoPortrait`).
  - `plain`: Bagger-drawn solid-colour pieces: a 1 px grey line on each side, a darker strip for
    the title bar, the dark body. Needs nothing from the client beyond coloured textures, which
    the addon already uses.
  The tier is `metal` only when the helper, both layouts and their atlases all exist (R2);
  otherwise `plain`. One tier for the whole addon: the window and the legend never mix.
- **Rationale**: The reference is the game's own window, so the closest match is the game's own
  frame art placed by the game's own helper, which already knows the size, offset and mirroring
  of each piece. The plain tier is the fallback FR-019 asks for, and it is what the window is
  today plus lines, so it cannot fail.
- **Alternatives considered**:
  - *Create `BaggerFrame` from the game's portrait window template.* Rejected: the template adds
    children and scripts Bagger does not control (its own background, title, inset), a missing
    template makes `CreateFrame` fail for the whole window, and it changes the frame that the
    secure item buttons hang from.
  - *Place the eight border atlases by hand.* Rejected: it repeats what the helper does and needs
    per-piece sizes and offsets that could only be found by trial in game.
  - *Backdrop with the tooltip border file.* Rejected: the backdrop API differs between client
    generations (001 avoided it for that reason), a missing file path cannot be noticed at run
    time (003 R7), and it gives no portrait corner.
  - *Ship Bagger's own border art.* Rejected: the spec assumes the client's art, so the window
    follows the client's style; art files would also need an image tool chain the repo lacks.
- **VERIFY IN-GAME**: G1 (helper, layouts and atlases exist), G2 (how it looks on a test frame,
  and the measured insets).

## R2 - Deciding the tier (Principle I)

- **Decision**: `ns.Compat.HasNineSlice(layoutName)` is true when `NineSliceUtil` is a table with
  an `ApplyLayoutByName` function and the layout is known (`NineSliceUtil.GetLayout(name)` when
  present, else `NineSliceLayouts[name]`). `ns.Compat.ApplyNineSlice(frame, layoutName)` calls
  the helper inside `pcall` and returns whether it succeeded. The pure function
  `ns.Theme.PickTier(caps)` returns `metal` when `caps.windowLayout`, `caps.panelLayout` and
  `caps.atlases` are all true, else `plain`. `caps.atlases` is `ns.Compat.HasAtlas` for each
  name in `ns.Theme.METAL_ATLASES` (the list is filled from G1's output). If `ApplyNineSlice`
  still fails at build time, the skin drops to `plain` for that build and every later one.
- **Rationale**: Same pattern as the sort icon (003 R7): look the art up before using it, in
  `Compat`, with a fallback. The decision itself is pure, so it is unit-tested.
- **Alternatives considered**: checking each piece separately and mixing tiers per piece
  (rejected: a half-metal frame looks broken; FR-019's "that piece falls back" is met by the
  whole frame being the piece, and by the independent fallbacks of R4 and R5).

## R3 - Window geometry (spec FR-004, FR-015, FR-016)

- **Decision**: The pure table `ns.Theme.METRICS[tier]` holds, in UI units:
  - `inset` `{ left, right, top, bottom }`: the room the chrome takes inside the window. The
    item grid starts at (`inset.left`, `inset.top`) and the window size is the grid size plus the
    insets. `top` includes the title bar, `bottom` the footer.
  - `overhang` `{ left, right, top, bottom }`: how far art reaches outside the window rectangle
    (the border pieces and the corner icon). Used for the screen clamp.
  - `titleHeight`, `footerHeight`, `buttonSize`, `medallion` (size and offset of the corner icon).
  `ns.Theme.WindowSize(gridW, gridH, tier, minWidth)` returns the window size;
  `ns.Theme.ClampInsets(tier)` returns the four numbers for `SetClampRectInsets`, so that the
  overhang stays on screen. `UI/Frame.lua` uses these instead of `UI.TITLE_HEIGHT`,
  `UI.FOOTER_HEIGHT` and the implicit zero side inset. `Logic/Layout.lua` is not changed: the
  grid, its padding, the column rule and the scale rule stay as they are (FR-012).
- **Values**: `plain` is known now: inset 1/1/25/25 (a 1 px line, a 24 px title bar, a 24 px
  footer), no overhang except the corner icon. `metal` starts with the same numbers as
  placeholders and is set from G2, which prints where the helper put the pieces.
- **Rationale**: The grid maths has 60+ unit tests and decides the column count; keeping the
  chrome outside it means the item layout cannot change (US4-4). One place for the numbers keeps
  the title bar, the footer and the clamp consistent, and makes "no overlap" (SC-003) a unit
  test: for the smallest and largest grid, the title row (icon, title, three buttons, close
  button) fits inside the window width.
- **Size limit**: the 001 contract says the window is "at most 1000 x 620". Those numbers are the
  grid's limits (`Layout.DEFAULTS.maxWidth/maxHeight`); the window has always been taller by the
  title bar and footer. The window is now also wider by the side insets. The contract sentence is
  corrected in this feature's contract.
- **Saved position (FR-015, SC-007)**: the saved anchor is a point of `BaggerFrame` relative to
  `UIParent`; the frame, its anchor and the schema are untouched, so the position carries over.
  For a top-left or centre anchor the window grows by a few units around it, which the clamp
  absorbs.

## R4 - Corner icon (spec FR-003)

- **Decision**: A texture on a non-interactive child frame above the border, showing
  `Interface\Icons\INV_Misc_Bag_08` (the icon already named in `Bagger.toc`). In the `metal` tier
  it sits in the ring that the portrait layout draws and is made round by the first of these the
  client has: `SetPortraitToTexture(texture, path)`, else a circular mask
  (`CreateMaskTexture` with the game's portrait mask), else the square icon inset so the ring
  hides its corners. In the `plain` tier it is the square icon with a 1 px gold rim, overlapping
  the top-left corner. It has no script and takes no mouse input, so it never blocks dragging.
- **Rationale**: The reference shows a round icon in a ring overlapping the border; the ring
  comes with the portrait layout, so only the round crop needs a ladder. The lookups are function
  existence checks, which are reliable, and go through `ns.Compat.SetPortrait(texture, path)`.
- **Alternatives considered**: the player's portrait (rejected: the spec says a bag icon); a
  clickable icon (rejected: spec assumption, no click action).
- **VERIFY IN-GAME**: G3 (which of the two round-crop functions exist; the icon shows).

## R5 - Close button (spec FR-005)

- **Decision**: Keep the `UIPanelCloseButton` template the window already uses, and move it to
  the position the tier gives (`METRICS[tier].close`). No art of our own.
- **Rationale**: The reference's close button is the client's standard one, so the template
  should already draw it in that style; it also keeps the click behaviour unchanged for free.
- **VERIFY IN-GAME**: G4, by eye. If the template's art is not the red and gold square, the
  alternative is to set the button's textures from atlases named by G4's second line; if those
  are missing too, the template's look stays (FR-019).

## R6 - Title-bar buttons (spec FR-006, FR-007)

- **Decision**: One builder, `ns.Skin.MakeButton(parent)`, used for sort, groups and legend:
  a square button of `METRICS[tier].buttonSize` with a dark fill, a 1 px gold rim (four
  solid-colour textures), the existing square highlight texture, and a face that is either an
  icon (sort: the atlas or broom icon chosen in 003, inset by the rim) or a letter in the title
  colour (groups `G`/`Г`, legend `?`). The on/busy state stays `LockHighlight`, and in addition
  the rim switches to the brighter "on" gold. Order and anchors are as today: close, legend,
  groups, sort, right to left. The `UIPanelButtonTemplate` use is dropped.
- **Rationale**: The reference's secondary buttons are dark squares with a thin gold rim. Drawing
  the rim from solid colours gives three identical buttons with no dependency on client art, and
  removes the mismatch between two red panel buttons and one icon button. Letters stay because no
  verified icon exists for "groups" or "legend" (spec assumption), and they are already localized.
- **Alternatives considered**: atlas icons for groups and legend (rejected for now: names
  unverified, and not asked for); a rim from a client border texture (rejected: one more gate for
  a 1 px line).

## R7 - Footer (spec FR-008, FR-009)

- **Decision**: `ns.Skin.MakeBox(parent)` builds the counter box: a small frame with a dark fill,
  a 1 px grey rim and a white text, sized to its text plus padding after every `UpdateFooter`
  (text-only work, safe in combat: the box is not a secure frame). It sits at the bottom left
  inside the inset; the money frame keeps its template and moves to the bottom right inside the
  inset, on the same baseline. `UI.MIN_WIDTH` keeps both apart (unit-tested with the widest
  count, `999/999`, and the money width the 001 plan assumed).
- **Rationale**: Matches the "26/40" box of the reference with no art dependency.

## R8 - Text colours (spec FR-010)

- **Decision**: Use the client's font objects rather than colour numbers where one exists:
  `GameFontNormal` (gold) for the window title and the legend title and button letters,
  `GameFontHighlightSmall` (white) for the counter and the legend rows, `GameFontDisableSmall`
  (grey) for inactive text. Today the legend rows are gold (`GameFontNormalSmall`); they become
  white. Each lookup keeps the existing candidate-list fallback of `UI/Legend.lua`.
- **Rationale**: The reference's colours are the client's standard font colours; using the font
  objects follows the client on both locales (FR-020) and needs no numbers.

## R9 - Title text and the narrow window (spec edge case)

- **Decision**: The title is anchored on both sides: left to the corner icon's right edge, right
  to the sort button's left edge, one line, no word wrap, left-justified. The client shortens a
  one-line string that does not fit. The minimum window width is unchanged (320), and the unit
  test of R3 checks that icon + buttons + close button leave a positive title width at that
  width.
- **Rationale**: No measuring code and no per-locale numbers.

## R10 - Legend panel (spec FR-011)

- **Decision**: `UI/Legend.lua` calls the same `ns.Skin.ApplyWindow(panel, { portrait = false })`
  and takes its content offsets from the returned insets. The title moves into the title bar.
  Rows, swatches and the keyring row are otherwise unchanged; the swatch colours are untouched.
  The panel still opens beside the window; the gap between them grows by the two overhangs so
  the borders do not overlap.
- **Rationale**: One skin function for both frames is what makes them "one addon" (US3).

## R11 - Combat and taint (Principle II)

- **Decision**: All chrome is built once in `UI.BuildFrame` (and in the legend's lazy `build`)
  from non-secure frames and textures. After that the chrome follows the window through its
  anchors; the only later calls are `SetSize` on `BaggerFrame` and `SetPoint` on item buttons,
  both already in `layoutAll`, which already runs out of combat only. `SetClampRectInsets` is
  called once at build. Nothing is hooked; no Blizzard global is touched; item buttons keep their
  secure template and their look.
- **Risk**: `NineSliceUtil` is game code called from addon code. It only creates and anchors
  textures on our own frame, so it cannot taint a secure path, and it runs once. G2 includes a
  combat open/close to confirm.

## R12 - Performance (Principle IV, spec SC-005)

- **Decision**: No new event, timer or `OnUpdate`. About 30 textures and 3 small frames are
  created once per session for the window, and about 12 for the legend on first use. A refresh
  does the same work as today plus one box resize.

## R13 - Visibility for testing

- **Decision**: `/bagger debug` prints one more line, `skin: metal` or `skin: plain`, next to
  the existing "empty slot art" line, so the in-game checklist can record which tier was tested.
- **Rationale**: The two tiers look different; a checklist result is only meaningful with the
  tier named.

## R14 - Effect on earlier documents

- `specs/001-combined-bag-categories/contracts/ui-window.md`: a note under "Window layout" and
  "Group button" pointing to this feature's contract for the title bar, the footer, the button
  builder and the size sentence (R3).
- The in-game checklists of 001 to 003 are not edited: SC-002 requires them to pass unchanged.
- `README.md` (screenshot/description of the window, if any) and `CHANGELOG.md` get an entry.
- No change to `BaggerDB`, to the locale tables, or to `Logic/Layout.lua`.

## Open items resolved by gates

| Gate | Question | If it fails |
|------|----------|-------------|
| G1 | Do `NineSliceUtil`, the two layouts and their atlases exist? | Tier is `plain` everywhere |
| G2 | Does the metal frame look like the reference on a test frame, and what are its insets and overhang? | Tier is `plain`; or the numbers are adjusted |
| G3 | Which round-crop function exists; does the bag icon show? | Square icon under the ring |
| G4 | Does the standard close button already look like the reference's? | Atlas textures, else unchanged |

## Gate results

All four gates are answered (2026-12-20): the tier on this client is `metal`.

### G1 - frame helper, layouts, atlases (T001): passed, 2026-12-20

Run by the user in game.

- G1a printed `function`, `table`, `table`: `NineSliceUtil.ApplyLayoutByName` exists, and
  `NineSliceLayouts` has `PortraitFrameTemplate` and `ButtonFrameTemplateNoPortrait`.
- G1b printed for `PortraitFrameTemplate` (plus `disableSharpening`, which is not a piece):

| Piece | Atlas | x | y |
|-------|-------|---|---|
| TopLeftCorner | `UI-Frame-PortraitMetal-CornerTopLeft` | -13 | 16 |
| TopRightCorner | `UI-Frame-Metal-CornerTopRight` | 2 | 16 |
| BottomLeftCorner | `UI-Frame-Metal-CornerBottomLeft` | -13 | -8 |
| BottomRightCorner | `UI-Frame-Metal-CornerBottomRight` | 2 | -8 |
| TopEdge | `_UI-Frame-Metal-EdgeTop` | 0 | 0 |
| BottomEdge | `_UI-Frame-Metal-EdgeBottom` | 0 | 0 |
| LeftEdge | `!UI-Frame-Metal-EdgeLeft` | 0 | 0 |
| RightEdge | `!UI-Frame-Metal-EdgeRight` | 0 | 0 |

- G1c was not needed (G1b printed atlas names).
- **Decision**: the `metal` tier is possible, subject to G2. Both candidate layout names in
  `Logic/Theme.lua` are right. The eight atlas names above are the list for T017.
- **Not known**: the atlas names of `ButtonFrameTemplateNoPortrait` (legend); only the layout's
  existence was checked.

### G3 - round bag icon (T003): passed with the game's own mask, 2026-12-20

Run by the user in game. What the screenshots show is Claude's reading, not the user's words.

- G3a printed `nil` and a function: `SetPortraitToTexture` does not exist on this client,
  `CreateMaskTexture` does, so the round crop has to come from a mask.
- The game's own map window rounds its portrait with a mask texture of file ID 130924
  (`WorldMapFrame.BorderFrame.PortraitContainer.CircleMask`, no atlas).
- G3b, changed to use a mask: the icon `Interface\Icons\INV_Misc_Bag_08`, 58 x 58 at TOPLEFT
  (-5, 7) of the test frame, with a mask of file ID 130924 and both wrap modes
  `CLAMPTOBLACKADDITIVE`, is round and sits in the portrait ring, without corners or a gap.
- The path `Interface\CharacterFrame\TempPortraitAlphaMask` is neither verified nor disproved. An
  attempt with it "stayed square", but the test frame may have been missing at that moment.
- **Decision for T017**: medallion size 58, x -5, y 7 in the metal tier. `Compat.SetPortrait` has to
  use file ID 130924 instead of the path before the metal tier is switched on.
- **Finding for T017**: the ring reaches about 50 units below the window's top edge, below the title
  strip. With a top inset of only the title strip it would cover the first item slots, so the
  metal `inset.top` has to leave room for it.

### G4 - close button (T004): template's look kept, 2026-12-20

- G4a: the user sent a screenshot of the Bagger 0.2.0 window. Its close button is a red square with
  a gold cross and a gold rim, the same style as the reference's. This is Claude's reading of the
  screenshot, not a statement by the user; V3 of the in-game checklist confirms it by eye.
- G4b was not run: it is only needed when the buttons differ.
- **Decision**: the look of `UIPanelCloseButton` is kept (research R5); T017 sets no textures on it.

### G2 - metal test frame (T002): passed, 2026-12-20

- G2a, run by the user: no error reported. Claude's reading of the user's screenshot, not the
  user's words: a complete nine-piece frame with joined corners, a portrait ring overhanging the
  top-left corner, a darker title strip with a thin line under it, the dark body visible inside.
  The border looks thin and bronze-gold, not grey.
- **Look approved** by the user on 2026-12-20: "the bronze-gold border is fine". The tier is `metal`.
  The layout was changed later, see the decision on the ring.
- G2b on the 300 x 200 test frame (rounded; offsets from the frame's top-left corner):

| Piece | Left | Top | Width | Height |
|-------|------|-----|-------|--------|
| TopLeftCorner | -13 | 16 | 95 | 95 |
| TopRightCorner | 207 | 16 | 95 | 95 |
| BottomLeftCorner | -13 | -108 | 95 | 100 |
| BottomRightCorner | 207 | -108 | 95 | 100 |

- Overhang for T017: left 13, right 2 (207 + 95 - 300), top 16, bottom 8 (108 + 100 - 200). It
  matches the offsets G1b printed.
- Insets, measured by Claude on the pixels of the G2a screenshot (1 pixel = 1 unit: the dark body is
  300 wide), in units from the frame's edge inwards: side borders 6, bottom border 6; title strip
  from 2 to 20 below the top edge, its lower line and shadow down to 26. The portrait ring
  reaches about 50 below the top edge. Accurate to about 1 unit; V2-V4 confirm them in game.
- G2c: the user created the test frame in combat, with `ButtonFrameTemplateNoPortrait`, and reported
  "In combat, no errors". The frame was drawn correctly (Claude's reading of the screenshot). The
  moment combat ended was not mentioned; V18 and V19 cover it.
- **Corner icon, the user's wish** on 2026-12-20: "size 50 looks good, but make frame circle radius
  less". The 50 is the icon on the test frame at TOPLEFT (-1, 3), the same centre as 58 at (-5, 7)
  in G3; it replaces the size in G3's decision.
- **Decision on the ring** by the user on 2026-12-20: "use the drawn ring at 42/38" (trial below).
  It replaces the size 50, which was meant for the game's ring, and the medallion numbers of G3.
- Attempt to read the insets from the game's own map window (16:50:34, not a quickstart gate): the
  command failed with "attempt to perform arithmetic on a nil value" at `WorldMapFrameBg`, so a
  position call returned nil. Whether the map was open is not known. No insets were read.
- From that error's dump: the reference window, `WorldMapFrame.BorderFrame`, uses the layout
  `PortraitFrameTemplateMinimizable`, not the `PortraitFrameTemplate` that G2a tested. How the two
  differ on this client has not been checked. It also has the regions `Bg`, `TitleContainer`,
  `PortraitContainer`, `NineSlice`, `TopTileStreaks`, `InsetBorderTop`, `Underlay`, `CloseButton`
  and `MaximizeMinimizeFrame`.
- The game was running Bagger 0.2.0, not this branch.
- Trial of a separate, smaller ring (2026-12-20, 300 x 200 test frame), run by the user; no error
  reported. Read by Claude from the screenshot's pixels, accurate to about 1 unit:
  - `ButtonFrameTemplateNoPortrait` draws on this client: the same border and title strip, a plain
    top-left corner, corners joined. This also covers the legend.
  - A gold `SetColorTexture` disc of 42 with the mask of G3 and the round icon of 38 on top, centred
    at (16, -12), gives a flat gold ring that ends about 33 below the top edge.
  - This layout's left border starts 4 units inside the frame and ends at 10; the other sides are
    as measured above. A body that fills the whole frame shows as a dark 4-unit strip outside the
    left border.
  - The icon's own grey edge lines show inside the ring; cropping the texture would remove them.
- **Decision for T017**: the window and the legend both use `ButtonFrameTemplateNoPortrait`; Bagger
  draws the ring (gold disc 42, round icon 38, mask file ID 130924) on the window. Not confirmed by
  the user, to be checked with V2 and V11: the cropped icon and the body starting 4 units inside the
  left edge.

### Entered by T017

`Logic/Theme.lua` holds the layout name, seven atlas names from G1 (the portrait corner is not used;
the plain corner's name was not printed) and the metal metrics: inset 10 / 6 / 26 / 30 (the
bottom with the 24-unit footer), body 4 units in on the left, title bar from 2 to 20, buttons 18 (22 in T030, 16 since T032),
medallion 42 at (-5, 9) with a rim of 2. The overhang is that of the visible art (0 / 1 / 5 / 2), not
of the pieces' transparent margins that G2b printed. The close button's place is an estimate.
Whether `C_Texture.GetAtlasInfo` knows the seven names was not tested (G1c was skipped): if
`/bagger debug` prints `skin: plain` in V1, that is the first thing to check.

### The game's own ring (T031), 2026-12-20

- After seeing the window the user asked to "use default frame icon ring instead of golden". The ring
  is a closed circle inside the atlas `UI-Frame-PortraitMetal-CornerTopLeft`: 60 of its 95 units,
  from 0.084 to 0.716 across and 0.077 to 0.706 down (pixels of the G2a screenshot, to about 1 unit).
  That part, cropped round with the mask of G3, can be drawn at any size.
- The user tried it on the live window and chose "`/run BSZ(50,16,-12)` looks good": ring 50, icon 0.88
  of it (44), centre (16, -12). No screenshot and no printed atlas fields were sent, so the code reads
  the file as `file` or `filename` and falls back to the gold ring.
- The ring ends 37 below the window's top edge. `inset.top` is 30 instead of 26, so the first slot
  starts at 38. The legend shares the insets and gets the same 4 units under its title bar.

### Title-bar buttons without a border (T032), 2026-12-20

- The user asked to "remove border for title buttons" and for size 16 ("make buttons smaller", "use
  16"), after 22 in T030. This replaces the gold rim and the brighter on / busy rim of R6: those
  states are shown by the locked highlight alone, and the sort icon is still desaturated while busy.
- The dark fill stayed in T032, because the user had not yet answered whether it should go. T033
  removed it (below).
- The sort atlas reaches 2 units beyond the button, the 3 of T030 in proportion to the size.

### Title-bar buttons without the dark fill (T033), 2026-12-20

- The user: "remove the dark fill behind the buttons". Only the sort icon and the two letters show on
  the title bar. This replaces the fill of R6; the counter box kept its own until T035.
- On and busy are still shown by the locked highlight alone. The user has not said whether that is
  clear enough, so nothing was added; quickstart V8 checks it.

### Bigger close button in the corner (T034), 2026-12-20

- The user: "make make close button bigger" and "ancor to top-right corner", then chose by trying it
  in game: `c:SetSize(28,28)`, `c:SetPoint("TOPRIGHT",BaggerFrame,"TOPRIGHT",0,3)`. It was 24 at
  (0, 1). This settles the estimate noted under "Entered by T017".
- Its centre stays 11 below the window's top edge, the centre of the title bar (2 to 20), so the sort,
  groups and legend buttons, anchored to its side, do not move up or down. A test holds that.
- `plain` was not mentioned by the user. Claude's choice: the same 28 at (0, 1), centred on its title
  bar (1 to 25); it was 24 at (-1, -1).
- The button ends 25 (`metal`) and 27 (`plain`) below the top edge, above the first slots at 38 and
  33. The clamp rectangle already reaches 13 and 6 up, so it is unchanged. The title loses 4 units in
  `metal` and 3 in `plain`.

### Free-slot count without a box (T035), 2026-12-20

- The user: "remove border for free items count". Asked whether the dark background should go too or
  only the rim: "Remove both". This replaces the counter box of R7.
- The count is a font string on the content frame, as the money's text fallback is, so it stays above
  the border art. `Skin.MakeBox`, `COLORS.boxFill` and `COLORS.boxRim` had no other use and are gone.
- Place (Claude's choice): the text starts where the box began, at the inset plus the margin of 8, in
  line with the first item column (grid padding 8). It was 6 further right, behind the box's padding.
  Its height is unchanged: centred in the footer, as the money is. The money did not move.
