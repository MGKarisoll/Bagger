# Data Model: Inventory Frame Redesign

No saved data changes: `BaggerDB` keeps schema version 2 and gets no new key (spec FR-018). The
shapes below are constants and one value decided per session. Decisions: [research.md](./research.md).

## Tier

The look of all Bagger frames for this session (research R1, R2).

| Value | Meaning |
|-------|---------|
| `metal` | The game's nine-piece metal frame; the game's portrait ring is drawn separately, smaller |
| `plain` | Bagger-drawn lines and strips in solid colours (fallback, always available) |

- Decided once, the first time a frame is skinned, from `Capabilities`; never changes back to
  `metal` after a failed apply.
- One value for the window and the legend.

## Capabilities (input of the tier decision)

| Field | True when |
|-------|-----------|
| `windowLayout` | the game's frame helper exists and knows the layout of the window |
| `panelLayout` | the helper knows the layout of the legend (the same one since gate G2) |
| `atlases` | every name in `Theme.METAL_ATLASES` is known to the client |

Rule: `metal` only when all three are true; anything else, including a missing or non-table
argument, gives `plain`.

## Theme (pure constants, `Logic/Theme.lua`)

| Field | Content |
|-------|---------|
| `COLORS.body` | near-black, slightly see-through (r, g, b, a) |
| `COLORS.titleBar` | darker than the body (plain tier only) |
| `COLORS.border` | grey of the plain border line |
| `COLORS.rim` | gold of the rim around the corner icon (`plain`, or when the ring art is missing) |
| `COLORS.boxFill`, `COLORS.boxRim` | counter box only |
| `RING` | atlas with the game's portrait ring, and the part of it to show (metal tier; not needed for the tier decision, its fallback is a gold ring) |
| `FONTS.title`, `FONTS.readout`, `FONTS.inactive` | ordered candidate lists of client font object names (research R8) |
| `ICON` | texture path of the corner icon |
| `WINDOW_LAYOUT`, `PANEL_LAYOUT` | layout names for the metal tier |
| `METAL_ATLASES` | atlas names the metal tier needs (from gate G1) |
| `METRICS[tier]` | see below |

Validation (unit-tested): every colour has four numbers in 0..1; `body.a` < 1; every category
colour of `ns.Categories` differs from `COLORS.body` by a fixed minimum contrast (spec FR-013,
SC-006); both tiers have every metric.

## Metrics (per tier, UI units)

| Field | Meaning |
|-------|---------|
| `inset.left/right/top/bottom` | room the chrome takes inside the window; `top` includes the title bar and the room the corner icon needs, `bottom` the footer |
| `overhang.left/right/top/bottom` | how far art reaches outside the window rectangle |
| `titleHeight`, `footerHeight` | heights of the two bars inside the insets |
| `buttonSize` | side of a title-bar button: 16 in both tiers, never more than `titleHeight` |
| `buttonGap` | space between title-bar buttons |
| `close` | offset of the close button from the window's top-right corner (x, y) and its size: 28 at (0, 3) in `metal`, (0, 1) in `plain`. Its vertical centre is the title bar's, because the other buttons are anchored to its side |
| `medallion` | corner icon: size, offset from the window's top-left corner, and width of its gold rim |
| `body.left/right/top/bottom` | distance of the dark body from the window's edges (the border art may start inside the window) |
| `titleTop` | distance of the title bar from the window's top edge |
| `margin` | space between chrome and content in the title bar and footer |

Derived (pure functions):

- **Window size** = (max(gridWidth, minWidth) + inset.left + inset.right,
  gridHeight + inset.top + inset.bottom).
- **Grid origin** = (inset.left, inset.top) from the window's top-left corner; an item position
  is the grid origin plus the position `ns.Layout.Compute` returns (unchanged).
- **Clamp insets** = the overhang, with the left and top at least as large as the part of the
  medallion outside the window, in the sign convention of the clamp call.
- **Title width** at a given window width = window width minus medallion, the three buttons,
  their gaps, the close button and margins. Must be > 0 at `minWidth` for both tiers.
- **Footer fit**: counter box width for `999/999` plus the money width plus margins is at most
  `minWidth` minus the side insets.

## Frames (what exists after build)

| Frame | Parent | Mouse | Notes |
|-------|--------|-------|-------|
| `BaggerFrame` | `UIParent` | yes (drag) | unchanged: name, strata, movable, clamped, saved anchor |
| chrome (border, title strip, body) | `BaggerFrame` | no | below the item buttons |
| medallion | `BaggerFrame` | no | above the border |
| sort / groups / legend buttons | `BaggerFrame` | yes | same order and actions as today |
| close button | `BaggerFrame` | yes | same template as today |
| counter box | `BaggerFrame` | no | holds the free/total text |
| money | `BaggerFrame` | as today | same template as today |
| item button holders and buttons | content | as today | untouched |
| legend panel | `UIParent` | as today | same skin, no medallion |

## Invariants

- The item grid (positions relative to the grid origin, columns, order, scale) is exactly what
  `ns.Layout` returns today.
- No frame created by this feature is secure, and none is created, moved, shown or hidden in
  combat by this feature's code, except text and size of the counter box.
- No new global: all new frames are unnamed.
