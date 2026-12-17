# Changelog

All notable changes to Bagger are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### 0.1.0

#### Changed

- Spec: the Hearthstone is always shown first (even though it is Miscellaneous), in both layouts;
  the keyring is shown in the combined window as specialty slots (dimmed when empty, not counted in
  the free-slot total) and the default keyring window is hidden; items stay in the continuous
  category-ordered grid by default (already so).

- Items flow in one continuous grid by category order, without category name headers.

#### Added

- The Hearthstone is always shown first in the window, in both layouts.
- The keyring is shown in the combined window after the bags as specialty slots (dimmed when empty,
  not counted in the free-slot total); the default keyring window is no longer shown.
- Combined bag window showing all bags in one frame.
- Title-bar button (`G` / `Г`) to separate item groups, one row each; remembered per character.
- Colour-coded item categories, classified by numeric item class/subclass IDs
  (identical on ruRU and enUS clients).
