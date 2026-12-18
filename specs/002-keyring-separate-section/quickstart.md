# Quickstart: Validating the Keyring Section

## 1. Offline checks (every change)

```bash
luacheck .    # 0 warnings, 0 errors
busted        # all specs pass
```

Expected new/changed unit coverage (contracts: [layout-and-legend.md](./contracts/layout-and-legend.md)):

- `Layout.Group`: keyring slots only in `KEYRING` (keys first, then empty), after `EMPTY`; omitted
  without keyring slots; a pinned item in the keyring appears only in `PINNED`; `EMPTY` has no keyring
  slots.
- `Layout.Compute`: block starts on a new row with `groupGap` in **flat** and **separate** modes;
  identical block positions in both modes relative to the block's top; no gap when the block is the
  first content; block not padded to a full row; toggling the mode never changes block-internal
  offsets; no block gives the 001 result.
- `Layout.ColumnsFor`: block rows and the extra group are included.
- `Legend.Rows`: the `KEYRING` row appears only with `hasKeyring`, has no `color`.
- `Inventory.ScanBag`: `rec.keyring` true only for the keyring bag; `FreeAndTotal` unchanged.

## 2. Install

Link or copy the repository root to `Interface/AddOns/Bagger` and `/reload`
(setup as in 001 quickstart §2). No new client API is used, so §3 of 001 needs no new `/run` lines.

## 3. In-game checklist (UNVERIFIED until run on the client)

| # | Steps | Expected | Spec |
|---|-------|----------|------|
| K1 | "Separate groups" off; carry 1+ keys; open the window | Carried items flow as one grid; the keys and the keyring's empty slots form a block on a new row with a small gap above it, after all bag slots | FR-001, FR-002, US1-1 |
| K2 | Turn "separate groups" on | Carried-bag groups separate; the keyring block is in the same place, same gap, same contents | FR-001, FR-005, US1-2/3 |
| K3 | Toggle back off | The block does not move relative to its own slots | FR-005, SC-003 |
| K4 | Add a key / remove a key (window open) | The key appears/disappears inside the block; never in the bag grid | FR-004, FR-010, US1-4 |
| K5 | Empty keyring only (no keys) | The block is made of the dimmed empty slots | Edge cases |
| K6 | Open the legend | A text-only "Keyring" row ("Связка ключей" in ruRU), no swatch | FR-006, US2-1 |
| K7 | Free-slot footer with empty keyring slots | Unchanged; keyring empties not counted | FR-007, SC-005 |
| K8 | Right-click a key, in and out of combat | Used like any item; bracket is the key's Miscellaneous colour; no "action blocked" | FR-008 |
| K9 | Carry the Hearthstone in the keyring if possible, else skip | It is first in the window and not repeated in the block | FR-012 |
| K10 | Fill all bag slots; keyring full | The window fits the screen or is scaled; block fully visible | FR-014a 001 |
| K11 | Enter combat, change keys, leave combat | Block updates when combat ends; keys usable meanwhile | FR-010 |
| K12 | `/reload`, login with no Lua errors | No errors (BugSack or `/console scriptErrors 1`) | Constitution gate |
| K13 | With keys in the keyring, open a vendor, the bank and a mailbox (window closed beforehand); sell one bag item by right-click, attach one to a mail, drag one to the bank | The window opens and closes as in 001; the keyring block is in place in both modes; the bag-item interactions work as before; no "action blocked" | Constitution gate, 001 FR-002a, 001 FR-003 |
