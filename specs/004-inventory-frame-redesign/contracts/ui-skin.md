# Contract: Window Skin

Amends [001 ui-window.md](../../001-combined-bag-categories/contracts/ui-window.md) § Window
layout, § Group button and § Legend, and [003 sort.md](../../003-sort-bags-button/contracts/sort.md)
§ `ns.UI`, for appearance only. Triggers, hooks, item buttons, combat behaviour and locale keys
of those contracts are unchanged. Shapes: [data-model.md](../data-model.md).

## Player-facing window

```text
 (icon)──────────────────────────────────────────────┐
 ( bag ) Bagger                       [S] [G] [?] [X] │  title bar
 (____)───────────────────────────────────────────────┤
 │                                                    │
 │   item grid (unchanged: order, columns, colours)   │  body, near-black
 │                                                    │
 ├────────────────────────────────────────────────────┤
 │ [ 12/80 ]                              12g 34s 56c │  footer
 └────────────────────────────────────────────────────┘
```

| Part | Requirement | Spec |
|------|-------------|------|
| Border | Narrow metal edge (bronze-gold on this client) on four sides with corner pieces (`metal`), or a 1 px grey line (`plain`) | FR-001, FR-019 |
| Title bar | Strip across the top, darker than the body; title `ns.L.TITLE` in the title font, one line, shortened when it does not fit | FR-002, FR-010 |
| Corner icon | Bag icon at the top-left corner, overlapping the border; round in the game's portrait ring at 50 with an icon of 44 (`metal`; a flat gold ring when that art is missing), or square with a gold rim (`plain`); no mouse input | FR-003 |
| Body | Near-black, slightly see-through; the grid is set in by the tier's insets plus the grid's own padding (8) | FR-004 |
| Close button | Standard close button at the top right; closes the window | FR-005 |
| Buttons | Right to left: close, legend `?`, groups, sort. Three identical squares of 22, as high as the visible close button (in `metal` they cover the border lines around the title strip): dark fill, 1 px gold rim, square highlight on hover | FR-006 |
| Button states | Groups on and sort busy: highlight locked and the rim in the brighter gold; sort busy also desaturates its icon (as today) | FR-007 |
| Tooltips | Unchanged texts and anchors | FR-007 |
| Counter box | Free/total (`FREE_SLOTS`) in a box with dark fill and 1 px grey rim, bottom left, in the readout font | FR-008 |
| Money | Bottom right, inside the inset, same baseline as the counter box | FR-009 |
| Dragging | Drag anywhere on the window that is not a button or item; the corner icon does not block it; the window and its overhanging art stay on screen | FR-015 |

Size: the item grid is at most 1000 x 620 UI units as before (this corrects the 001 sentence,
which named the window); the window is larger by the tier's insets. The scale rule is unchanged.

## Legend panel

Same border, body and title bar as the window, without the corner icon. `LEGEND` in the title
font in the title bar; rows in the readout font; swatch colours, row order, the specialty row and
the keyring row unchanged. Opens beside the window with a gap that keeps the two borders apart.

## `ns.Theme` (new, `Logic/Theme.lua`, pure: no WoW API; unit-tested)

| Member | Contract |
|--------|----------|
| `Theme.COLORS`, `Theme.FONTS`, `Theme.ICON`, `Theme.WINDOW_LAYOUT`, `Theme.PANEL_LAYOUT`, `Theme.METAL_ATLASES`, `Theme.METRICS` | Constants (data-model § Theme, § Metrics) |
| `Theme.RING` | The atlas that holds the game's portrait ring (`atlas`) and the fractions of it to show (`part`) |
| `Theme.PickTier(caps)` | `"metal"` when `caps.windowLayout`, `caps.panelLayout` and `caps.atlases` are all `true`; else `"plain"`. Never errors on nil or a non-table |
| `Theme.WindowSize(gridW, gridH, tier, minWidth)` | Returns `width, height` (data-model § Derived). Unknown tier is treated as `plain` |
| `Theme.GridOrigin(tier)` | Returns `x, y` of the grid's top-left corner inside the window |
| `Theme.ClampInsets(tier)` | Returns `left, right, top, bottom` for the screen clamp |
| `Theme.TitleWidth(windowW, tier)` | Width left for the title text |
| `Theme.PickFont(candidates, exists)` | First name for which `exists(name)` is truthy, else nil |

## `ns.Skin` (new, `UI/Skin.lua`, WoW-facing)

| Member | Contract |
|--------|----------|
| `Skin.Tier()` | The session's tier; decides it on first call from `ns.Compat` and `ns.Theme.PickTier` |
| `Skin.ApplyWindow(frame, opts)` | Builds border, title strip and body on `frame`, once (a second call returns the same result). `opts.portrait` (default false) adds the corner icon. Returns `chrome`: `{ tier, titleBar, medallion }`, where `titleBar` is a region to anchor title-bar content to. Falls back to `plain` if the metal apply fails. Creates only unnamed, non-secure, mouse-disabled children |
| `Skin.MakeButton(parent)` | Square title-bar button (fill, rim, highlight), no face, no scripts except hiding the tooltip on leave |
| `Skin.SetFace(button, face)` | `face.atlas`, `face.texture` or `face.text`; exactly one is used, in that order of preference. `face.outset` (optional) enlarges an icon whose art has an empty margin |
| `Skin.SetOn(button, on)` | Locks or unlocks the highlight and switches the rim colour |
| `Skin.MakeBox(parent)` | Counter box; returns a frame with `SetText(text)` that also resizes the box to the text |
| `Skin.Font(kind)` | Font object name for `"title"`, `"readout"` or `"inactive"`, or nil |

## `ns.Compat` (amended)

| Member | Contract |
|--------|----------|
| `Compat.HasNineSlice(layoutName)` | True when the game's frame helper exists and knows the layout. Never errors |
| `Compat.ApplyNineSlice(frame, layoutName)` | Applies the layout inside `pcall`; returns true on success |
| `Compat.SetAtlasPart(texture, name, part)` | Shows a part of an atlas (fractions left, right, top, bottom); returns false, with the texture untouched, when the client lacks the art. Never errors |
| `Compat.MaskRound(texture)` | Crops a texture to a circle with the game's portrait mask (file ID 130924, gate G3); returns false when the client cannot mask |
| `Compat.SetPortrait(texture, path)` | Shows `path` round on `texture` with the first available method; returns `"portrait"`, `"mask"` or `"square"` |

The game names behind these (`NineSliceUtil`, `NineSliceLayouts`, `SetPortraitToTexture`,
`CreateMaskTexture`) appear in `Compat.lua` only.

## `ns.UI` (amended, `UI/Frame.lua`, `UI/Money.lua`)

- `UI.BuildFrame` calls `Skin.ApplyWindow(frame, { portrait = true })`, sets the clamp insets
  once, and builds the three buttons with `Skin.MakeButton`. `UI.BuildLegendButton`,
  `UI.BuildGroupsButton`, `UI.BuildSortButton` keep their names, arguments, scripts and tooltips.
- `UI.UpdateGroupsButton` and `UI.UpdateSortButton` use `Skin.SetOn`.
- `UI.UpdateFooter` sets the counter box's text.
- `layoutAll` places buttons at `Theme.GridOrigin` plus the layout position and sizes the window
  with `Theme.WindowSize`. `UI.TITLE_HEIGHT` and `UI.FOOTER_HEIGHT` are removed; `UI.MIN_WIDTH`
  stays.
- `Money.Init` anchors the money display from the tier's inset instead of the fixed 8 and 6.

## `ns.Legend` (amended, `UI/Legend.lua`)

`build` calls `Skin.ApplyWindow(panel, { portrait = false })`, takes its paddings from the tier,
and uses `Skin.Font`. `Legend.Rows` and `Legend:Toggle` are unchanged.

## `/bagger debug` (amended, `Core.lua`)

One more line: `skin: metal` or `skin: plain`.

## Unchanged

`BaggerDB` (schema 2), locale tables, `ns.Layout`, `ns.Inventory`, `ns.ItemButtons`, `ns.Sort`,
`ns.Sorter`, hooks, globals (`BaggerFrame`, `BaggerDB`, `SLASH_BAGGER1`, and the names the game
requires: `BaggerMoneyFrame`, `BaggerItemButtonN`).
