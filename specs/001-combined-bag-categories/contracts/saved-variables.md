# Contract: SavedVariables

Declared in `Bagger.toc`:

```text
## SavedVariables: BaggerDB
```

## Schema v1

```lua
BaggerDB = {
  version = 1,                       -- integer; bump on every schema change
  chars = {
    ["<Realm>-<Character>"] = {
      position = {                   -- nil until the player first moves the window
        point = "BOTTOMRIGHT",
        relativePoint = "BOTTOMRIGHT",
        x = -60, y = 120,
      },
    },
  },
}
```

## Rules

- `ns.DB.Migrate` runs on `ADDON_LOADED` for `Bagger` before anything reads the table.
- `nil` → fresh v1. A future v2 must add a migration step v1 → v2 and must not delete keys it
  does not own.
- Values that fail validation (x/y that is not a finite number, unknown anchor point) fall back to the default
  position. They are never treated as an error.
