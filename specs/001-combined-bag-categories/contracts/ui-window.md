# Contract: Combined Bag Window (player-facing UI)

## Open / close triggers (FR-002, FR-002a)

| Player action | Result |
|---|---|
| Bag key (`ToggleBackpack`) | Toggles `BaggerFrame` |
| Open-all-bags key (`ToggleAllBags`; on builds without it, `OpenAllBags()` with no argument) | Toggles `BaggerFrame` |
| Click backpack or bag slot (`ToggleBag(0..ns.Compat.MaxBag())`) | Toggles `BaggerFrame` |
| Game opens bags (vendor, mail, bank, auction house, trade → `OpenAllBags`/`OpenBackpack`/`OpenBag`) | Shows `BaggerFrame` (FR-002a) |
| Game closes bags (`CloseAllBags`, `CloseBackpack`, `CloseBag`, e.g. on leaving the vendor) | Hides `BaggerFrame` if the game opened it; leaves it open if the player had opened it before (FR-002a) |
| Escape | Hides `BaggerFrame` (`UISpecialFrames`) |
| Bank bag slots (bag IDs above `ns.Compat.MaxBag()`) | Not intercepted; default behaviour |

No default `ContainerFrameN` for bags 0..`ns.Compat.MaxBag()` stays visible while Bagger is loaded.

### Hook behaviour

Each hooked function maps to exactly one action:

| Function | Action |
|---|---|
| `ToggleBackpack`, `ToggleBag`, `ToggleAllBags` | toggle |
| `OpenBag`, `OpenBackpack`, `OpenAllBags` | show |
| `CloseBag`, `CloseBackpack`, `CloseAllBags` | hide, if the game opened the window |

- On a build without `ToggleAllBags`, the open-all key calls `OpenAllBags()` itself, so there
  `OpenAllBags(forceOpen)` toggles unless `forceOpen` is truthy. **VERIFY IN-GAME** (quickstart §4
  rows 2, 3, 14, 22 and 23)
- On such a build the game's own opening (FR-002a) is expected to arrive as `OpenBackpack`,
  `OpenBag` or `OpenAllBags` with a truthy argument, so it still counts as a show action and
  sets `openedByGame`. If the game instead calls `OpenAllBags()` with no argument at a vendor,
  bank, mailbox, auction house or trade, the call cannot be told apart from the key press: the
  window would not close on leaving, and a window that was already open would close. Quickstart
  §4 rows 22 and 23 fail in that case; stop and raise it with the user (tasks.md T026).
- Nested calls: Blizzard functions call each other (for example `ToggleAllBags` → `OpenAllBags` →
  `OpenBackpack`), and post-hooks fire innermost first. Bagger remembers the window's shown state
  at the first hook of a `GetTime()` tick and computes every later hook in that tick from that
  remembered state (toggle → the opposite of it, show → shown, hide → hidden). The outermost call
  fires last, so it decides, and one key press never toggles twice.
- Who opened the window (FR-002a): when the window goes from hidden to shown, Bagger records
  `openedByGame = true` if the deciding (outermost) hook of that tick was a show action, and
  `false` if it was a toggle action or `/bagger`. A hide action from a `Close*` hook hides the
  window only while `openedByGame` is true, which is how the default bags behave: bags the player
  opened before visiting a vendor stay open on leaving. Escape, the close button, a toggle and
  `/bagger` always hide. Any hide clears the flag. **VERIFY IN-GAME** (quickstart §4 rows 22
  and 23)

## Window layout (top to bottom)

1. **Title bar**: addon name, a legend toggle button (`?`), and a close button. Drag to move
   (FR-007).
2. **Category sections** in fixed order: Quest items, Equipment, Consumables, Crafting materials,
   Miscellaneous, Junk. Each has a header in its category colour and its item buttons. Empty
   sections are hidden (FR-014).
3. **Empty** area: all empty slots, no category brackets. Empty slots of general-purpose bags come
   first; empty slots of specialty bags (quiver, ammo pouch, soul shard bag, profession bags)
   follow and are dimmed (§ Item button). Hidden, with its header, when no slot of either kind is
   empty (FR-014).
4. **Footer**: free slots `N/Total` on the left, both numbers counting general-purpose bag slots
   only (FR-005), and money on the right (FR-015).

The window is at most 1000 × 620 UI units, which fits five 36-slot bags at the default scale.
Only with larger bags is the whole window scaled down with `SetScale` (out of combat) instead of
scrolling (data-model.md § Layout).

## Item button

- Shows the standard icon, stack count, cooldown, quality border, lock desaturation and tooltip.
- Has colour corner brackets (right-angle, 2 px thick, 11 px arms) on the top-right and bottom-left corners in the category colour; hidden for empty slots (FR-009, R8).
- An empty slot of a specialty bag is dimmed with a black overlay at 55% alpha over the slot
  background (FR-014, R13). The overlay is hidden as soon as the slot holds an item; items in
  specialty bags look like any other item.
- Interactions follow `ContainerFrameItemButtonTemplate` behaviour exactly (FR-003).

## Legend (FR-012)

A small panel titled with `LEGEND`, listing the six categories, each with a colour swatch and its localized name, followed
by one row showing a dimmed slot swatch with the `SPECIALTY_SLOT` text. Toggled
by the `?` button (tooltip `LEGEND`); hidden by default; the setting is not persisted in this feature.

## Combat behaviour (FR-014a, Principle II)

- Open, close, use, drag and link all work in combat.
- Contents that change during combat update the icon, count, bracket colour and specialty-slot
  dimming in place. Section
  membership and positions update on `PLAYER_REGEN_ENABLED`.

## Localized strings (locale keys)

`TITLE`, `CAT_QUEST`, `CAT_EQUIPMENT`, `CAT_CONSUMABLE`, `CAT_CRAFTING`, `CAT_MISC`, `CAT_JUNK`,
`EMPTY`, `FREE_SLOTS` (`"%d/%d"`), `LEGEND`, `SPECIALTY_SLOT`. The `enUS` and `ruRU` tables are provided.
