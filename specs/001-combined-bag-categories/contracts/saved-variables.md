# Contract: SavedVariables

Declared in `Bagger.toc`:

```text
## SavedVariables: BaggerDB
```

## Schema v2

```lua
BaggerDB = {
  version = 2,                       -- integer; bump on every schema change
  chars = {
    ["<Realm>-<Character>"] = {
      position = {                   -- nil until the player first moves the window
        point = "BOTTOMRIGHT",
        relativePoint = "BOTTOMRIGHT",
        x = -60, y = 120,
      },
      separateGroups = false,        -- nil until the player first clicks the group button (FR-017)
    },
  },
}
```

## Rules

- `ns.DB.Migrate` runs on `ADDON_LOADED` for `Bagger` before anything reads the table.
- `nil` → fresh v2. Each schema change adds a migration step and must not delete keys it does not
  own. v1 → v2 (flat layout amendment): adds the per-character `separateGroups` flag, absent in v1
  and meaning `false`; the step only drops a `separateGroups` that is not a boolean.
- Values that fail validation (x/y that is not a finite number, unknown anchor point) fall back to the default
  position, a `separateGroups` that is not `true` is `false`. They are never treated as an error.
- `separateGroups` is written when the player clicks the group button and read on every layout.
  It is stored per character, like `position`.
