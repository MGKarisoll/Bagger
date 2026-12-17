# Contract: Combined Bag Window (player-facing UI)

## Open / close triggers (FR-002)

| Player action | Result |
|---|---|
| Bag key (`ToggleBackpack`) | Toggles `BaggerFrame` |
| Open-all-bags key (`OpenAllBags` / `ToggleAllBags`) | Toggles `BaggerFrame` |
| Click backpack or bag slot (`ToggleBag(0..NUM_BAG_SLOTS)`) | Toggles `BaggerFrame` |
| Game opens bags (vendor, mail, bank, trade → `OpenAllBags`/`OpenBackpack`) | Shows `BaggerFrame` |
| Game closes bags (`CloseAllBags`, `CloseBackpack`) | Hides `BaggerFrame` |
| Escape | Hides `BaggerFrame` (`UISpecialFrames`) |
| Bank bag slots (bag IDs above `NUM_BAG_SLOTS`) | Not intercepted; default behaviour |

No default `ContainerFrameN` for bags 0..NUM_BAG_SLOTS stays visible while Bagger is loaded.

## Window layout (top to bottom)

1. **Title bar**: addon name, a legend toggle button (`?`), and a close button. Drag to move
   (FR-007).
2. **Category sections** in fixed order: Quest items, Equipment, Consumables, Crafting materials,
   Miscellaneous, Junk. Each has a header in its category colour and its item buttons. Empty
   sections are hidden (FR-014).
3. **Empty** area: all empty slots, no colour stripe.
4. **Footer**: free slots `N/Total` on the left (FR-005) and money on the right (FR-015).

The window is at most 1000 × 620 UI units, which fits five 36-slot bags at the default scale.
Only with larger bags is the whole window scaled down with `SetScale` (out of combat) instead of
scrolling (data-model.md § Layout).

## Item button

- Shows the standard icon, stack count, cooldown, quality border, lock desaturation and tooltip.
- Has a 3 px stripe on the left edge in the category colour (FR-009, R8).
- Interactions follow `ContainerFrameItemButtonTemplate` behaviour exactly (FR-003).

## Legend (FR-012)

A small panel listing the six categories, each with a colour swatch and its localized name. Toggled
by the `?` button; hidden by default; the setting is not persisted in this feature.

## Combat behaviour (FR-014a, Principle II)

- Open, close, use, drag and link all work in combat.
- Contents that change during combat update the icon, count and stripe colour in place. Section
  membership and positions update on `PLAYER_REGEN_ENABLED`.

## Localized strings (locale keys)

`TITLE`, `CAT_QUEST`, `CAT_EQUIPMENT`, `CAT_CONSUMABLE`, `CAT_CRAFTING`, `CAT_MISC`, `CAT_JUNK`,
`EMPTY`, `FREE_SLOTS` (`"%d/%d"`), `LEGEND`. The `enUS` and `ruRU` tables are provided.
