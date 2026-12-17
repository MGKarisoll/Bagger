---
paths:
  - "Bagger/Logic/**"
  - "tests/**"
---

# Rules for pure logic and its tests

- `Bagger/Logic/*.lua` must not reference any WoW API, frame, event or global (`GetItemInfo`,
  `CreateFrame`, `C_Container`, `GetLocale`, …). Inputs come in as plain tables (e.g. item facts
  gathered by `ns.Compat`); outputs are plain values. If a function needs game data, the caller
  in an API-bound module fetches it and passes it in.
- Pure functions never error on missing or unknown input: `nil` fields and unknown class IDs map to
  a defined fallback (e.g. `"MISC"`), as the contracts in `specs/*/contracts/modules.md` specify.
- Every behaviour change in `Bagger/Logic/` comes with a busted spec in
  `tests/unit/<module>_spec.lua`. Load modules through `tests/helpers/load.lua`, not `require`.
- Keep tests deterministic and offline: no WoW stubs beyond what the module under test receives
  as arguments.
- Run `busted` and `luacheck Bagger/` before calling the change done.
