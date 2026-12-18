# Changelog

All notable changes to Bagger are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

Nothing yet.

## [0.1.0] - unreleased (pending in-game verification)

`## Version: 0.1.0` is set in `Bagger.toc` (`## Interface: 16001`, WoW Forever 1.60.1 build 71427).
The release is **not tagged and has no date** yet: the in-game verification tasks (T026, T036,
T039, T060, T045) are incomplete. See "Known issues" below.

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

Not yet verified in game (rows marked open in `specs/001-combined-bag-categories/research.md`):

- Opening and closing the window when the game opens bags at a vendor, mailbox, bank, auction house
  or trade window.
- Right-click use of keys in the keyring section, in and out of combat.
- The money display renders in game (2026-12-17), but its update after a vendor transaction, zero money
  (`0c`) and six-figure gold are not yet confirmed.
- The refresh time was measured under 50 ms (2026-12-18, one reading each: 3.69 ms on a full
  inventory, 6.17 ms after a loot burst; no refresh ran in combat and no error appeared). Not yet
  seen: the reading after the fight ends, and, for an item looted in combat (it appeared in the window within about 1-2 seconds, user 2026-12-18), its stack count and bracket colour and that it sits in its category's place once combat ends. Opening the bags
  and right-clicking a potion/food in combat worked with no error (user statements, 2026-12-18; item,
  tries and fight not described, no screenshot).
- The bag key, open-all key and bag-slot clicks, and that every item of a full inventory is shown
  exactly once (checked by slot count only; the empty keyring slots stay dimmed and uncounted at 0/76).
