# Contract: Item Slot Look

Amends [001 ui-window.md](../../001-combined-bag-categories/contracts/ui-window.md) § Item button
(frame and quality border) and [001 modules.md](../../001-combined-bag-categories/contracts/modules.md)
§ `ns.Inventory` (item data arriving late). Interactions, brackets, dimming, count, cooldown and
combat behaviour of those contracts are unchanged. Shapes: [data-model.md](../data-model.md).

## Player-facing slot

| Part | Requirement | Spec |
|------|-------------|------|
| Background | The client's empty-slot art on every slot, also under an icon; plain: dark square | FR-001, FR-004, FR-011 |
| Border | The client's slot border on every slot, the same for empty and filled; plain: thin blue-grey line. Never both | FR-002 to FR-004, FR-011 |
| Quality mark | Common and better: the client's mark around the icon in the colour of the client's bags (grey for common); plain: thin line in that colour. Poor, unknown, empty: none | FR-006 to FR-009, FR-011 |
| Order | Background, border, icon, quality mark, brackets, dimming, count | FR-010 |
| Highlight | The template's hover and pressed art, the size of the slot | FR-005 |

## `ns.SlotLook` (new, `Logic/SlotLook.lua`, pure: no WoW API; unit-tested)

| Member | Contract |
|--------|----------|
| `SlotLook.CANDIDATES` | `{ background = {...}, border = {...}, quality = {...} }`, ordered art records |
| `SlotLook.PLAIN`, `SlotLook.SHARED` | The marker values `"plain"` and `"shared"` |
| `SlotLook.MIN_QUALITY` | 1 (common; gate G2b and the user's decision of 2026-12-22) |
| `SlotLook.Choose(exists)` | Returns the look (data-model § Slot look). `exists(record)` is called at most once per record |
| `SlotLook.Drop(look, piece, exists)` | Sets `piece` to `plain` after its art failed; chooses the border again if it was shared with that background |
| `SlotLook.QualityColor(quality, sources)` | Returns `r, g, b` or nil (data-model § Quality colour). Never errors on nil or malformed input |
| `SlotLook.Describe(look, piece)` | `client art (<name>)`, `client art (part of <name>)` or `plain` |

## `ns.Compat` (amended)

| Member | Contract |
|--------|----------|
| `Compat.HasArt(record)` | Whether the client has the art (research R2). Never errors; false for a malformed record |
| `Compat.SetArt(texture, record)` | Sets the atlas or file inside `pcall`; returns true on success |
| `Compat.QualityColorSources()` | Array of the client's quality colour tables that exist, best first; may be empty |

The names `GetFileIDFromPath`, `ITEM_QUALITY_COLORS`, `BAG_ITEM_QUALITY_COLORS` and `GetAtlasInfo`
appear in `Compat.lua` only.

## `ns.ItemButtons` (amended, `UI/ItemButtons.lua`)

- `Update(button, rec)` and `Clear(button)` keep their signatures and stay safe in combat: textures
  only.
- `ItemButtons.Look()` returns the session's look; chooses it on the first call.
- `SuppressTemplateArt` also hides `IconBorder` and any field that gate G2a names.
- `DiagnosticLine(button)` reports the normal texture and whether Bagger's lines are shown.
- Removed: `ItemButtons.ArtCandidates`, `ItemButtons.emptySlotArt`.

## `ns.Inventory` (amended, `Inventory.lua`)

`Inventory.OnItemInfo(itemID)` re-reads every occupied slot of that item that is pending or has no
quality, and passes those slots to `UI:RefreshButtons`, in combat too. A re-layout is still
requested only when a category changed, and still waits for the end of combat.

## `/bagger debug` (amended, `Core.lua`)

Replaces the `empty slot art:` line by:

```text
slot background: client art (bags-item-slot64)
slot border: client art (part of bags-item-slot64)
slot quality: plain
```

Example values; each line has one of the forms of `SlotLook.Describe`.

## Unchanged

`BaggerDB` (schema 2), locale tables, `ns.Layout`, `ns.Theme`, `ns.Skin`, `ns.Legend`, `ns.Sort`,
`ns.Sorter`, hooks, the button pool, and the addon's globals.
