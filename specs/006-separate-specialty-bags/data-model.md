# Data Model: Specialty Bags as Separate Sections

Amends `specs/001-combined-bag-categories/data-model.md` (§ BagSlot, § CategorySection, § Layout)
and `specs/002-keyring-separate-section`. Only what changes is listed. No SavedVariables change
(`BaggerDB` schema unchanged, FR-017).

## BagKind (new, `Logic/BagKinds.lua`, pure)

What sort of specialty bag a bag is, decided from numbers only (research R1, R2).

| Field | Type | Notes |
|-------|------|-------|
| `kind` | string | `REAGENT`, `QUIVER`, `AMMO`, `SOUL`, `ENCHANTING` or `GENERIC`; the final list after gates G1-G3 (FR-009b, research R2) |
| `bit` | number or nil | Item-family bit that maps to the kind; nil for `REAGENT` and `GENERIC` |
| `labelKey` | string | `BAG_KIND_<kind>`, a key of `ns.L` (enUS and ruRU) |

Rules:

- `reagentBag == true` gives `REAGENT`, whatever the family.
- Else the table is walked in its fixed order; the first entry whose `bit` is set in the bag's
  family mask gives the kind (bit test by arithmetic, no `bit` library, as `Sort.Accepts`).
- Else `GENERIC`. A family that is not a positive number also gives `GENERIC`.
- Herb, engineering, mining, leatherworking, tackle, cooking and accessory bags exist on the client
  but are left as `GENERIC` ("Specialty bag"): their family bit was not confirmed (research R2).
- Two bags of the same kind have the same `kind` and the same label (spec edge case).

## BagSlot (amended)

| Field | Change |
|-------|--------|
| `bagKind` | **New.** Set by `Inventory.ScanBag` on every scan: `ns.BagKinds.KindOf(family, reagentBag)` for a specialty bag that is not the keyring, `nil` for ordinary bags and the keyring. Display only; the sort does not read it. |
| `specialty`, `family`, `keyring`, `reagentBag` | Unchanged (FR-018). |

## CategorySection (amended)

Section order produced by `Layout.Group`:

```text
PINNED?  categories (Category.order)  EMPTY?  SPECIALTY_BAG*  KEYRING?
```

| Section | Holds | Flags |
|---------|-------|-------|
| `PINNED` | pinned items from any bag, keyring included (unchanged) | |
| category | occupied slots of **ordinary** bags only, in input order | |
| `EMPTY` | empty slots of **ordinary** bags only, in input order | |
| `SPECIALTY_BAG` (new, one per bag) | every slot of one specialty bag that is not pinned: items in slot order, then empty slots in slot order | `block = true`, `bag` = bag ID, `kind` = the slots' `bagKind` (`GENERIC` if nil) |
| `KEYRING` | unchanged (002) | `block = true` |

Validation rules:

- A slot with `specialty == true` and `keyring ~= true` appears only in `PINNED` or in the
  `SPECIALTY_BAG` section of its own bag (FR-006); every occupied slot appears exactly once.
- `SPECIALTY_BAG` sections are in the order their bags first appear in the input (bag order,
  FR-005); a bag's slots are never split over two sections.
- A `SPECIALTY_BAG` section with no slots is omitted; one with only empty slots is kept (edge case).
- With no specialty slot in the input, the result equals the pre-feature result (FR-013).

## Layout (amended)

- A `block` section starts on a new row with `groupGap` above it in both modes (002, unchanged);
  now there can be several, one after another (FR-003, FR-008).
- Worst-case height in `ColumnsFor` counts each block: `ceil(b_i / columns)` rows and one group per
  block (research R4).

## Legend row (amended)

| Row | Fields | When |
|-----|--------|------|
| category | `{ key, labelKey, color }` | always (unchanged) |
| specialty slot swatch | built by the panel (unchanged) | always |
| bag kind (new) | `{ key = "SPECIALTY_BAG", labelKey = "BAG_KIND_<kind>" }`, no `color` | one per `SPECIALTY_BAG` block, in block order |
| keyring | `{ key = "KEYRING", labelKey = "KEYRING_SECTION" }`, no `color` | client has a keyring (unchanged) |

The panel's bag-kind rows follow the last layout pass (research R5): they change when the blocks
change, not earlier.

## State transitions

None new. A bag swap is a rescan (`BAG_UPDATE` → `Flush` → `ScanBag`) followed by a re-layout,
deferred to `PLAYER_REGEN_ENABLED` in combat (001 FR-014a).
