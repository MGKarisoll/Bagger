# Contract: Combined Bag Window (player-facing UI)

## Open / close triggers (FR-002, FR-002a)

| Player action | Result |
|---|---|
| Bag key (`ToggleBackpack`) | Toggles `BaggerFrame` |
| Open-all-bags key (`ToggleAllBags`; on builds without it, `OpenAllBags()` with no argument) | Toggles `BaggerFrame` |
| Click backpack or bag slot (`ToggleBag(0..ns.Compat.MaxBag())`) | Toggles `BaggerFrame` |
| Keyring key or button (`ToggleKeyRing` does not exist here; the game's function is unknown, VERIFY IN-GAME; `ToggleBag`/`OpenBag` with `ns.Compat.KeyringBag()` are triggers) | Toggles (or shows) `BaggerFrame`: the keys are always in the combined window (FR-020) |
| Game opens bags (vendor, mail, bank, auction house, trade → `OpenAllBags`/`OpenBackpack`/`OpenBag`) | Shows `BaggerFrame` (FR-002a) |
| Game closes bags (`CloseAllBags`, `CloseBackpack`, `CloseBag`, e.g. on leaving the vendor) | Hides `BaggerFrame` if the game opened it; leaves it open if the player had opened it before (FR-002a) |
| Escape | Hides `BaggerFrame` (`UISpecialFrames`) |
| Bank bag slots (bag IDs above `ns.Compat.MaxBag()`) | Not intercepted; default behaviour |

No default `ContainerFrameN` for bags 0..`ns.Compat.MaxBag()` stays visible while Bagger is loaded.
The same holds for the default keyring window (the `ContainerFrameN` whose bag is
`ns.Compat.KeyringBag()`; `ContainerFrame2`, "Связка ключей", on this client): it is hidden after
every hook and whenever it is shown (`OnShow`), since the game's way of opening it is unknown (FR-020). When `KeyringBag()` is nil, nothing about the keyring is hooked or hidden.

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

> Appearance amended by [004 ui-skin.md](../../004-inventory-frame-redesign/contracts/ui-skin.md): border, title bar, corner icon, title-bar buttons, free-slot box and
> text colours. Content, order and behaviour below still apply.

1. **Title bar**: addon name, a separate-groups toggle button (`G` on enUS, `Г` on ruRU), a legend
   toggle button (`?`), and a close button, right to left: close, `?`, group button. Drag to move
   (FR-007). The group button's tooltip is `GROUPS` plus the state (`GROUPS_ON` / `GROUPS_OFF`);
   it shows a locked highlight while the state is on (§ Group button).
2. **Item grid**: first the pinned items (the Hearthstone, FR-018), then the groups in fixed order:
   Quest items, Equipment, Consumables, Crafting materials, Miscellaneous, Junk. **No category names or other headers are drawn** (FR-014). By
   default (separate groups off) the buttons flow as one continuous grid: no row break or gap
   between groups, groups told apart by their bracket colour (FR-017). With separate groups on,
   each group (and the empty slots) starts a new row with a small gap above it; the pinned items
   form the first group, alone on the first row. Groups without items take no room. By
   default the groups are concatenated into one continuous grid in category order (inside a group,
   bag order); the group button is opt-in.
3. **Empty slots** come last, after the last category group, with no category brackets and no
   label. Empty slots of general-purpose bags come first; empty slots of specialty bags (quiver,
   ammo pouch, soul shard bag, profession bags, the keyring) follow and are dimmed (§ Item button). Nothing is
   drawn when no slot of either kind is empty (FR-014).
4. **Footer**: free slots `N/Total` on the left, both numbers counting general-purpose bag slots
   only (FR-005), and money on the right (FR-015).

The item grid is at most 1000 × 620 UI units, which fits five 36-slot bags at the default scale;
the window is larger by its border, title bar and footer (004 research R3).
Only with larger bags is the whole window scaled down with `SetScale` (out of combat) instead of
scrolling (data-model.md § Layout).

## Item button

> Amended by [005 item-slots.md](../../005-item-slot-redesign/contracts/item-slots.md): the slot
> frame and the quality border below are replaced by the slot look (background, border and quality
> mark, each with a plain version). Interactions, brackets, dimming, count and cooldown still apply.

- Every slot, empty or occupied, shows a Bagger-owned 1 px frame (neutral colour, BORDER layer, above the
  empty-slot art, below the icon); the template's own frame art (normal texture, decorative glows) is
  suppressed so no slot gets a second, inconsistent frame. Mouse-over highlight and cooldown stay the template's.
- Shows the standard icon, stack count, cooldown, quality border, lock desaturation and tooltip.
- A pinned item (FR-018) has the brackets of its own category (the Hearthstone: Miscellaneous).
- Has colour corner brackets (right-angle, 2 px thick, arm length = 3x thickness = 6 px) on the top-right and bottom-left corners in the category colour; hidden for empty slots (FR-009, R8).
- An empty slot of a specialty bag or of the keyring is dimmed with a black overlay at 55% alpha over the slot
  background (FR-014, R13). The overlay is hidden as soon as the slot holds an item; items in
  specialty bags look like any other item.
- Interactions follow `ContainerFrameItemButtonTemplate` behaviour exactly (FR-003).

## Group button (FR-017)

> Appearance amended by [004 ui-skin.md](../../004-inventory-frame-redesign/contracts/ui-skin.md): the button is drawn by `ns.Skin.MakeButton`, without
> `UIPanelButtonTemplate`, and its rim is brighter while on. Label, click and tooltip still apply.

A 20 × 20 title-bar button to the left of the `?` button, created like it (`UIPanelButtonTemplate`
with a plain-button fallback), labelled `GROUPS_BUTTON`. A click toggles "separate groups" (default
off), stores it per character in `BaggerDB.chars[key].separateGroups` and re-lays out the window.
While on, the button keeps its highlight (`LockHighlight`); while off, it does not. Tooltip: the
`GROUPS` text, then `GROUPS_ON` or `GROUPS_OFF`. The click only changes the layout; it never acts
on an item, and in combat the re-layout waits for `PLAYER_REGEN_ENABLED` while the setting and
button state change at once.

## Legend (FR-012)

> Appearance amended by [004 ui-skin.md](../../004-inventory-frame-redesign/contracts/ui-skin.md): the panel has the window's border, title bar and text colours. Rows,
> swatch colours and the toggle still apply.

A small panel titled with `LEGEND`, listing the six categories, each with a colour swatch and its localized name, followed
by one row showing a dimmed slot swatch with the `SPECIALTY_SLOT` text. Toggled
by the `?` button (tooltip `LEGEND`); hidden by default; the setting is not persisted in this feature.

## Combat behaviour (FR-014a, Principle II)

- Open, close, use, drag and link all work in combat.
- Contents that change during combat update the icon, count, bracket colour and specialty-slot
  dimming in place. Group
  membership and positions, including a change of the separate-groups choice, update on
  `PLAYER_REGEN_ENABLED`.

## Localized strings (locale keys)

`TITLE`, `CAT_QUEST`, `CAT_EQUIPMENT`, `CAT_CONSUMABLE`, `CAT_CRAFTING`, `CAT_MISC`, `CAT_JUNK`
(legend only), `FREE_SLOTS` (`"%d/%d"`), `LEGEND`, `SPECIALTY_SLOT`, `GROUPS_BUTTON`, `GROUPS`,
`GROUPS_ON`, `GROUPS_OFF`. The `EMPTY` key is removed with the headers. The `enUS` and `ruRU` tables are provided.
