# Changelog

All notable changes to Bagger are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Nothing yet.

## [0.1.0] - unreleased (pending in-game verification)

`## Version: 0.1.0` is set in `Bagger.toc` (`## Interface: 16001`, WoW Forever 1.60.1 build 71427).
The release is **not tagged and has no date** yet: the in-game verification tasks (T026, T036,
T039, T045) are incomplete (T060 completed 2026-12-18). See "Known issues" below.

### Added

- Combined bag window showing the backpack and all carried bags (including the reagent bag slot) in
  one frame; it replaces the default bag windows, which are hidden.
- Item categories Quest, Equipment, Consumables, Crafting, Miscellaneous and Junk, classified by
  numeric item class/subclass IDs so the ruRU and enUS clients behave identically.
- Colour-coded corner brackets on each item slot mark its category.
- `?` button in the title bar opens a legend of the category colours and the specialty-slot row.
- Items flow in one continuous grid in category order, without category name headers.
- Title-bar button (`G` / `Г`) to separate item groups, one row each; the choice is remembered per
  character.
- The Hearthstone is always shown first, in both layouts.
- The keyring is shown after the bags as specialty slots (dimmed when empty); the default keyring
  window is no longer shown.
- Free/total slot counter in the footer; specialty-bag and keyring slots are not counted.
- Gold, silver and copper display in the footer.
- Slash commands `/bagger` (toggle the window) and `/bagger debug`.
- Window position saved per character. SavedVariables schema v2 (`separateGroups` per character).

### Fixed

- Every item slot now has the same Bagger-drawn frame; the template's inconsistent blue frame art is suppressed (checked in game 2026-12-18).
- Item buttons now show their stack count, icon and the client's empty-slot art.
- Default bag frames, including the reagent bag frame, no longer stay open next to Bagger.
- Files missing from the `.toc` load list were added (placeholders resolved).

### Known issues

Not yet verified in game (rows marked open in `specs/001-combined-bag-categories/research.md`).
Most of the checklist passed on the user's statements of 2026-12-18 (see "Checklist batch results,
2026-12-18" there: opening and closing at the game's windows, bag keys, categories, window settings,
specialty bag, keyring and Hearthstone, standalone run; no screenshots, limits recorded). Still open:

- Row 4: every item of a full inventory shown exactly once, compared item by item (checked by slot
  count only: 84 slots on screen against 76 general-purpose plus 8 keyring slots; the empty keyring
  slots stay dimmed and uncounted at 0/76).
- Row 12: for an item looted in combat (it appeared within about 1-2 seconds, user 2026-12-18), its
  stack count and bracket colour, and that it sits in its category's place once combat ends.
- Row 19: the money display with zero money (`0c`) and with six-figure gold (it updates after
  selling and buying, user 2026-12-18, "gold is changing").
- Row 23: a window opened with the bag key stays open after leaving a vendor (not explicitly covered).
- Rows 28 and 29: the `G` button clicked in combat, and a full inventory with the button off and on
  (3.69 ms was read on a full inventory with the button off, 6.17 ms after a loot burst).
- Which function opens the default keyring window and whether `BAG_UPDATE` fires with bag `-1` on key
  changes (R14); the user reported the keyring checks "ok" without naming the function.
