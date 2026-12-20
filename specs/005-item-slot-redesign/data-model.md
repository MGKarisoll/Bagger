# Data Model: Item Slot Redesign

No saved data changes: `BaggerDB` keeps schema version 2 (spec FR-017). The shapes below are
constants and values held for one session. Decisions: [research.md](./research.md).

## Art record (constant, `SlotLook.CANDIDATES[piece][n]`)

| Field | Type | Meaning |
|-------|------|---------|
| `kind` | `"atlas"` or `"file"` | how the art is named |
| `name` | string | atlas name or texture path |
| `outset` | number, default 0 | units the image extends beyond the slot's edge on all sides, transparent margin included |
| `x`, `y` | number, default 0 | shift of the image: right, up |
| `reach` | number, default 0 | units the *visible* part extends beyond the slot's edge |
| `bordered` | boolean, default false | background only: the client's slot border is part of the image |

Validation (unit-tested): `kind` and `name` valid; `reach` between 0 and half of
`Layout.DEFAULTS.gap`; `bordered` only in the background list; a file is listed only with its gate
named in a comment.

## Slot look (decided once per session)

`SlotLook.Choose(exists)` returns one entry per piece:

| Piece | Possible values |
|-------|-----------------|
| `background` | art record, or `plain` |
| `border` | art record, `shared`, or `plain` |
| `quality` | art record, or `plain` |

Rules:

1. For each piece the first candidate for which `exists(record)` is true wins; none gives `plain`.
2. `border` is `shared` when the chosen background record has `bordered`; rule 1 is then skipped.
3. A piece never influences another, except through rule 2.

State: not chosen → chosen (first button drawn) → per piece, `plain` if applying the art fails
(never back to art). If a `bordered` background fails, a `shared` border is chosen again by rule 1.

## Plain versions

| Piece | Drawn |
|-------|-------|
| `background` | dark square (0.05, 0.05, 0.07, 0.9), as today's fallback |
| `border` | four 1-unit lines (0.35, 0.40, 0.50, 1), as today |
| `quality` | four 2-unit lines in the quality colour, along the slot's edge |

## Quality colour

`QualityColor(quality, sources)` gives a colour or nil:

| Quality | Result |
|---------|--------|
| nil, or not a number | nil |
| 0 (poor), 1 (common) | nil |
| 2 or more, in a source with numeric r, g, b | the colour of the first such source |
| 2 or more, in no source | nil |

The slot's mark depends only on `rec.facts` at the last update:

| Slot | Mark |
|------|------|
| empty, released, or colour nil | hidden |
| colour found | shown in that colour |

## Layers of a slot (bottom to top)

| Layer | Piece | Changed by 005 |
|-------|-------|----------------|
| `BACKGROUND` | slot background | candidates |
| `BORDER` | slot border | yes |
| `ARTWORK` 7 | icon, 2 units inside the slot | no |
| `OVERLAY` 4 | quality mark | new |
| `OVERLAY` 5 | category brackets | no |
| `OVERLAY` 6 | specialty dimming | no |
| `OVERLAY` 7 | stack count | no |
| template's `HIGHLIGHT` layer, `Cooldown` child | highlight, cooldown | no |

## Invariants

- Slot size (37), gap (2), positions and order are what `ns.Layout` returns today.
- Every slot uses the same look; a slot never shows both addon lines and client border art.
- A mark is never left over: every `Update` and `Clear` sets or hides it.
