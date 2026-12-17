---
paths:
  - "Bagger/**/*.lua"
  - "Bagger/**/*.toc"
---

# Rules for addon code

- Every file starts with `local addonName, ns = ...` (or `local _, ns = ...`) and attaches its
  module to `ns`. No new globals; if the game truly needs one, add it to `globals` in `.luacheckrc`
  and to the constitution check in the plan.
- Lua 5.1 only: no `goto`, no integer division `//`, no `table.unpack` (use `unpack`), no bitwise
  operators.
- Every WoW API you call must be in `.luacheckrc` `read_globals`. Adding one there means you are
  relying on it: make sure it's verified for the WoW Forever client or guarded through `ns.Compat`.
- Before touching layout, `SetPoint`, `Show`/`Hide`, or parenting of item buttons, check
  `InCombatLockdown()` and defer to `PLAYER_REGEN_ENABLED` (set a pending flag, don't queue
  closures per event).
- Hooks: `hooksecurefunc` post-hooks only. Never assign to a Blizzard global or a Blizzard
  frame's script handler.
- Don't create frames per event or per refresh; acquire from the existing pools.
- Adding or reordering files: update the load order in `Bagger/Bagger.toc`.
- Changing SavedVariables shape: bump `BaggerDB.version`, add a step in `ns.DB.Migrate`, add a
  busted case for it, and update `specs/*/contracts/saved-variables.md`.
- New user-facing text goes in `Bagger/Locale/enUS.lua` (and `ruRU.lua` when you can translate it).
