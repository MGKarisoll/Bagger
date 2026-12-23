# Data Model: Bag Hover Highlight

Runtime only. No SavedVariables change: `BaggerDB` schema, version and migrations are untouched
(FR-019). Amends nothing in the 001-006 data models; `BagSlot`, `CategorySection` and `Layout` are
read, never changed.

## HoverSource (new, `Logic/BagHover.lua`, pure)

One bag bar button Bagger listens to. Built once at login by `ns.BagHover.Sources`.

| Field | Type | Rule |
|-------|------|------|
| `name` | string | global name of the game's button (research R1 table; gate G1) |
| `bag` | integer, or `ns.BagHover.KEYRING` | 0 backpack; 1..`numBagSlots` bag slots; `numBagSlots + j` reagent bag slot j; `KEYRING` marker for the keyring button |

- Order: backpack, bag slots ascending, reagent bag slots ascending, keyring (bar order; only the
  scan on open depends on it, and at most one button can be under the mouse).
- `numReagentSlots` nil or 0 gives no reagent source; the keyring source is always listed and
  resolved at hover time.
- `ns.BagHover.BagOf(source, keyringBag)`: the number for a carried-bag source; `keyringBag` for
  the keyring source (nil when the client has none); nil for nil or malformed input.
- At runtime `UI/BagBar.lua` keeps a list of `{ source, button }` for the names that resolved to a
  frame with `HookScript` and `IsMouseOver` (at most 7 entries); missing names are dropped
  (FR-021).

## HoverTracker (new, `Logic/BagHover.lua`, pure)

The single hover state. One instance, owned by `UI/BagBar.lua`.

| Field | Type | Meaning |
|-------|------|---------|
| `shown` | boolean | the Bagger window is open |
| `source` | HoverSource or nil | the hovered bag bar button; nil when none or window closed |

Invariant: `source == nil` whenever `shown == false` (FR-009, FR-010). At most one source (FR-008).

### State transitions

| Event (caller) | Method | Result |
|----------------|--------|--------|
| `BaggerFrame` `OnShow` (`UI/BagBar.lua`) | `Open(underMouse)` | `shown = true`, `source = underMouse` (nil when the window itself reports `IsMouseOver()`, since it covers any bag button there (research R3, G2c), or when no visible source reports `IsMouseOver()`) (FR-011) |
| `BaggerFrame` `OnHide` | `Close()` | `shown = false`, `source = nil` (FR-010) |
| source button `OnEnter` | `Enter(s)` | if `shown`: `source = s` (replaces any other, FR-008); else nothing (FR-009) |
| source button `OnLeave` or `OnHide` | `Leave(s)` | if `source == s`: `source = nil` (FR-007); else nothing (late leave of a previous button) |
| query | `GlowBag(keyringBag)` | `BagOf(source, keyringBag)` when `shown` and `source`; else nil |

After every transition `UI/BagBar.lua` calls `ns.ItemButtons.SetGlowBag(tracker:GlowBag(ns.Compat.KeyringBag()))`.

## Glow (new, per item button, `UI/ItemButtons.lua`)

| Item | Where | Rule |
|------|-------|------|
| `ItemButtons.glowBag` | module field | bag ID whose slots glow, or nil; set only by `SetGlowBag` |
| `button.baggerGlow` | texture on the pooled item button | created lazily the first time it is shown; OVERLAY sub-level 7; inset 2 px; style `ns.BagHover.GLOW`; never saved |

- Shown exactly when the button is bound to `(bag, slot)` with `bag == glowBag` (set by
  `SetGlowBag` for already-bound buttons, by `Update` on every redraw).
- Hidden by `Clear` (on `Release`) so a pooled button never carries it (FR-014, SC-004).
- Never changes anything else on the button (FR-004, FR-013).

## GlowStyle (new constant, `ns.BagHover.GLOW`)

| Field | Value | Note |
|-------|-------|------|
| `r`, `g`, `b` | 0.45, 0.45, 1.0 | periwinkle; differs from every category colour (research R5) |
| `a` | 0.5 | |
| `blend` | `"ADD"` | additive: lightens, never hides the icon or count |
| `inset` | 2 | px, same as Bagger's icon; keeps the edge band (border, quality mark, brackets) clear |
| `sublevel` | 7 | OVERLAY, above the specialty dim (6) |

One look for all bags (spec Assumptions); the player judges it in game (quickstart §4 rows 13-15).
