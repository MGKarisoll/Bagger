# Changelog

All notable changes to Bagger are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- Bagger has a category in the game's AddOns list: "Bags", or "Сумки" on a Russian client.

## [0.3.0] - 2026-12-25

### Added

- Emptying a bag: with the Bagger window open, Shift+right-click on the button of an equipped bag or
  of the reagent bag slot on the game's bag bar moves that bag's items into the other carried bags,
  one at a time. Items first fill up stacks of the same item, then go into a specialty bag that
  accepts them, then into another ordinary bag, and into the backpack's free slots last, so that
  room is left there for the bag itself if possible. Specialty bags can be emptied too. The bag
  stays equipped; taking it off is up to the player.
- While a bag is being emptied, the slots in the window stay where they are and only their contents
  change; the window is rearranged once at the end. The slots of an ordinary bag that was emptied
  completely are then shown last among the empty slots, until the window is closed, something goes
  into that bag, it is taken off, or another bag is emptied.
- If not everything fits, what can be moved is moved, and a chat message says how many items stayed
  behind.
- A bag is not emptied in combat, with an item on the cursor or while a spell or item effect is
  waiting for a target. A running emptying stops with one chat message, without resuming, under the
  same kinds of conditions as a sort, or when such a spell or effect starts waiting. A click on the
  sort button or another emptying click stops it; an emptying click also stops a running sort. The
  sort button looks busy meanwhile.
- With the window closed the click does nothing new, and the backpack and keyring buttons do not
  change. With the window open, the emptying click leaves it open.

### Fixed

- When the bags change in combat, the slots the window shows and the free-slot count now follow at
  once instead of after combat. No slot moves until combat ends.

## [0.2.4] - 2026-12-23

### Added

- Pointing at a bag on the game's bag bar (backpack, bag slots, reagent bag slot, keyring) with the
  Bagger window open makes all of that bag's slots glow in the window, filled and empty, wherever
  they are shown. The glow follows the mouse, ends when it leaves or the window closes, and appears
  at once if the window opens with the mouse on a bag button (unless the window covers that
  button). It is visual only, with no setting; the layout, footer, legend, sort and bag buttons do
  not change.

## [0.2.3] - 2026-12-22

### Changed

- Every specialty bag (the reagent bag, quiver, soul bag, herb and other profession bags) is now
  shown as its own block above the keyring, one per bag: its items in bag order, then its empty
  slots. The blocks are the same with “separate groups” on or off, and the legend has one
  text-only line per block naming the bag's kind (reagent bag, quiver, ammo pouch, soul bag or
  enchanting bag; any other reads “Specialty bag”). Category groups and the empty-slot area now
  hold the slots of ordinary bags only. The free-slot counter, the dimming of specialty slots,
  sorting and settings do not change.

### Fixed

- Taking the reagent bag off with the window open now removes its slots at once.
- The legend panel widens to fit its longest line, so long lines (such as the specialty-slot line
  on ruRU) no longer run past its right border.

## [0.2.2] - 2026-12-22

### Changed

- The item slots are restyled after the client's own: the client's empty-slot art as the
  background, the client's slot border, and the client's frame in the quality colour around common
  and better items (grey for common, as in the client's bags; poor items get none). Each part
  falls back to a plain version drawn by Bagger on its own. Slot size and order, category brackets
  and settings do not change.
- `/bagger debug` shows `slot background:`, `slot border:` and `slot quality:` in place of
  `empty slot art:`.

### Fixed

- The quality colour of an item whose data arrives late now appears without reopening the window.

## [0.2.1] - 2026-12-20

### Changed

- The bag window and the legend are restyled after the client's map and quest log window: border,
  dark title bar, bag icon in the top-left corner, three title-bar buttons of one size,
  and the client's gold and white text colours. Where the
  client lacks the frame art, a plain border and title bar are drawn instead. Items, their order,
  the saved position and the settings do not change.
- `/bagger debug` shows the look in use (`skin: metal` or `skin: plain`).

## [0.2.0] - 2026-12-20

### Added

- Sort button in the title bar (the default bag clean-up icon, left of the groups button). One
  click puts the carried bags in a fixed order: Hearthstone, then the categories in the window's
  order, empty slots last; inside a category by quality, item type, item subtype, item ID and
  stack size, by numbers only, so the result is the same on ruRU and enUS and the same items always
  end in the same arrangement.
- The sort combines partial stacks of the same item before it places anything.
- The sort moves items into a specialty bag that accepts them (quiver, soul bag, profession bag,
  reagent bag) while it has room, and sorts each specialty bag inside. Nothing is moved out of a specialty bag,
  and the keyring is never touched. A move a specialty bag refuses is skipped for that sort.
- A second click on the button during a sort cancels it; the button looks busy while a sort runs.
- A sort does not start in combat and stops, with one chat message and without resuming, when
  combat starts, when the player picks up or uses up an item, when the bag contents change (loot),
  when the window closes, when a vendor, bank, mail or trade window opens or closes, when item data
  is still loading, or when the game does not answer in time. Nothing is left on the cursor.
- `/bagger debug` shows `HasPickup` and `HasItemFamily` among the Compat flags.

### Changed

- The reagent bag is treated as a specialty bag: its empty slots are dimmed and are not counted in
  the free/total numbers. The sort puts only reagents into it and takes nothing out of it.

- Inside a category group the window now shows the items in general-purpose bags first and the
  items in specialty bags after them. This only changes the picture when a specialty bag sits in a
  middle bag slot; with no specialty bag, or with it in the last slot, the window looks as before.
- Bagger now moves items, but only while a sort the player started with the sort button is
  running; it still never sells, deletes, uses, equips, mails or trades an item.

### Notes

- Verified in game on 2026-12-20 (WoW Forever 1.60.1, ruRU): the checklist of
  `specs/003-sort-bags-button/quickstart.md` §4 passed, with a reagent bag as the only specialty
  bag. Not run: S15b and S15c (a specialty bag in a middle bag slot) and S20 (enUS client). The
  15-second target (S12) was confirmed without measured times. Results:
  `specs/003-sort-bags-button/research.md` § Checklist results.

## [0.1.2] - 2026-12-19

### Added

- Keyring slots are shown as their own final block in the bag window, instead of being mixed into
  Miscellaneous or Empty.
- Legend: a text-only "Keyring" row (no colour swatch) describing that block.

### Notes

- Verified in game on WoW Forever (ruRU) on 2026-12-19: checks K1-K12 all passed.

## [0.1.1] - 2026-12-18

Metadata-only release: `## Version: 0.1.1` in `Bagger.toc`; no Lua code changed.

### Added

- Addon list icon (`## IconTexture: Interface\Icons\INV_Misc_Bag_08` in `Bagger.toc`) replacing the red
  question mark.
- Russian addon description (`## Notes-ruRU` in `Bagger.toc`) for the ruRU client.

### Notes

- Neither change is confirmed in game yet. The icon path is a standard Classic-era bag icon; if it is
  wrong, the only effect is that the red question mark comes back. The Russian description has not been
  seen in the AddOns list either. The 0.1.0 in-game checklist is unaffected (toc metadata only).

## [0.1.0] - 2026-12-18

First release. `## Version: 0.1.0` in `Bagger.toc` (`## Interface: 16001`, WoW Forever 1.60.1).
Verified in game on the ruRU client on 2026-12-18: the whole in-game checklist (quickstart.md §4,
rows 1-37; tasks T026, T036, T039, T041, T042, T045 and T060). Most rows passed on the user's written
statements, without screenshots; the limits are recorded in
`specs/001-combined-bag-categories/research.md`. See "Known issues / follow-ups" below.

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

### Known issues / follow-ups

T041 (research audit, `specs/001-combined-bag-categories/research.md`) is complete: 31 of 32 audit
rows VERIFIED, 0 FAILED, 1 PARTIAL, 0 OPEN. R14-window is verified: the `B` open-all-bags key opens
the default keyring window together with the bags and Bagger hides it (`ToggleKeyRing` does not
exist on this client). One item was accepted as partial:

- R14-event (accepted as partial): `BAG_UPDATE` fires with bag `-1` in a multi-bag burst (seen with
  bags 0 and 3, then one `BAG_UPDATE_DELAYED`); a stand-alone key add/remove and keyring growth were
  not isolated.

Recorded limits:

- The client was updated to build 71542 (Dec 16 2026) during verification; the constitution and
  `CLAUDE.md` still name build 71427. The interface number is unchanged (16001).
- Several checklist rows rest on the user's statements only (no screenshots, exact items and
  values not itemised).
