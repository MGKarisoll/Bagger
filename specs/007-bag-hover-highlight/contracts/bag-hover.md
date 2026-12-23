# Contract: Bag Hover Highlight

Module APIs added or amended by this feature. Source of truth for `/speckit-tasks` and
`/speckit-implement`. Data shapes: [../data-model.md](../data-model.md). Decisions:
[../research.md](../research.md).

## `ns.BagHover` (new, `Logic/BagHover.lua`, pure, no WoW API)

```lua
ns.BagHover.KEYRING            -- marker value used as HoverSource.bag for the keyring button
ns.BagHover.GLOW               -- { r = 0.45, g = 0.45, b = 1.0, a = 0.5, blend = "ADD", inset = 2, sublevel = 7 }

-- Bar order: backpack, CharacterBag0Slot.., CharacterReagentBag0Slot.., KeyRingButton.
-- numBagSlots: NUM_BAG_SLOTS (non-number -> 4, as ns.Compat.MaxBag); numReagentSlots: nil/0 -> none.
ns.BagHover.Sources(numBagSlots, numReagentSlots) -> array of { name = string, bag = integer | KEYRING }

-- integer for a carried-bag source; keyringBag for the KEYRING source (nil when nil); nil for bad input.
ns.BagHover.BagOf(source, keyringBag) -> integer | nil

ns.BagHover.NewTracker() -> tracker
tracker:Open(sourceOrNil)      -- window shown; sourceOrNil = the source under the mouse, or nil
tracker:Close()                -- window hidden; clears the source
tracker:Enter(source)          -- ignored while closed; else replaces the hovered source
tracker:Leave(source)          -- clears only when `source` is the hovered one
tracker:GlowBag(keyringBag) -> integer | nil   -- bag to glow now
```

Rules: see data-model.md § HoverTracker. No string from the client is read; names in `Sources` are
the game's frame names, not localized text (FR-020).

## `ns.ItemButtons` (amended, `UI/ItemButtons.lua`)

```lua
ns.ItemButtons.glowBag                  -- integer | nil, read-only outside SetGlowBag
ns.ItemButtons.SetGlowBag(bagOrNil)     -- no-op if unchanged; hide glow on bound[old] buttons,
                                        -- show it on bound[new] buttons; then glowBag = bagOrNil
ns.ItemButtons.Update(button, rec)      -- AMENDED: also shows button.baggerGlow when
                                        -- rec.bag == glowBag, hides it otherwise
ns.ItemButtons.Clear(button)            -- AMENDED: also hides button.baggerGlow
```

- `button.baggerGlow`: texture created on first need with `button:CreateTexture(nil, "OVERLAY",
  nil, GLOW.sublevel)`, inset `GLOW.inset` on all sides, solid colour via the module's `solid`
  helper (`SetColorTexture` or `SetTexture(r, g, b, a)`), `SetBlendMode(GLOW.blend)` when the
  texture has it. A button with no `CreateTexture` (test doubles) gets no glow and no error.
- Textures only: allowed in combat. Never calls `Show`/`Hide`/`SetPoint`/`SetParent`/`SetID` on the
  button itself, never `Acquire`s or `Release`s.

## `ns.BagBar` (new, `UI/BagBar.lua`)

```lua
ns.BagBar.Install()      -- once (flag); login step after UI.InstallHooks
ns.BagBar.found          -- array of { source = HoverSource, button = frame }, for tests and debugging
```

`Install`:

1. `sources = ns.BagHover.Sources(NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS)`; for each, `_G[name]`;
   keep it only if it is a table with `HookScript` and `IsMouseOver` functions (FR-021).
2. For each kept button: `HookScript("OnEnter", ...)` -> `tracker:Enter(source)` then apply;
   `HookScript("OnLeave", ...)` and `HookScript("OnHide", ...)` -> `tracker:Leave(source)` then
   apply (the hide hook covers a button hidden under the mouse, should no `OnLeave` fire). Each
   `HookScript` call in `pcall`; a failure drops that source only.
3. `ns.UI.BuildFrame():HookScript("OnShow", ...)` -> `tracker:Open(underMouse())` then apply;
   `HookScript("OnHide", ...)` -> `tracker:Close()` then apply.

`underMouse()`: nil, without scanning, when the window itself reports `window:IsMouseOver()` true
(the window covers whatever bag button lies under the pointer, so nothing glows; research R3, gate
G2c); otherwise the source of the first kept entry whose `button:IsVisible()` and
`button:IsMouseOver()` are both true, else nil. Every call is in `pcall`; an error counts as false.
A window call that errors, or a window without an `IsMouseOver` function, counts as "not over the
window", so the scan still runs (FR-011). `apply`: `ns.ItemButtons.SetGlowBag(tracker:GlowBag(ns.Compat.KeyringBag()))`.

Never: `SetScript` on a Blizzard frame, showing/hiding/moving a bag bar button, touching
`GameTooltip`, `OnUpdate`, timers, new events.

## `Core.lua` (amended)

Login step list gains `{ "BagBar.Install", function() ns.BagBar.Install() end }` right after
`UI.InstallHooks`. `/bagger debug` is unchanged.

## `Bagger.toc` (amended)

`Logic/BagHover.lua` after `Logic/Hooks.lua`; `UI/BagBar.lua` after `UI/Money.lua` (before
`Core.lua`).

## Unchanged

`Compat.lua`, `Inventory.lua`, `Sorter.lua`, `Logic/Layout.lua`, `Logic/Sort.lua`,
`Logic/Hooks.lua`, `UI/Frame.lua`, `UI/Legend.lua`, `UI/Skin.lua`, `Locale/*` (no new strings,
FR-019), `Logic/DB.lua` and the SavedVariables schema, `.luacheckrc` (no new globals: `_G` is
standard Lua; the button names are looked up through it).
