# Bagger Constitution

Bagger is a World of Warcraft addon for the WoW Forever client that manages the player's bags
(viewing, searching, organizing and sorting inventory).

## Core Principles

### I. Client API Fidelity

- Bagger MUST target the WoW Forever client and use only API functions, events and widgets that
  exist in that client: WoW Forever client version 1.60.1, build 71542 (Dec 16 2026), with
  `## Interface: 16001` (read in game on 2026-12-20 from `/bagger debug`, which prints
  `GetBuildInfo()`; first verified on 2026-12-17 as build 71427, Dec 10 2026).
- Code MUST NOT assume Retail-only or newer-expansion APIs (e.g. `C_Container`, `C_Item`)
  without a feature check (`if C_Container then ... else ... end`) and a working fallback.
- Every API dependency that is uncertain MUST be verified in-game before a feature is marked done.

Rationale: private and legacy clients diverge from Retail; an unverified API call breaks the addon
for every user on load.

### II. Combat-Safe & Taint-Free (NON-NEGOTIABLE)

- Bagger MUST NOT call protected functions or modify protected/secure frames during combat
  lockdown; any such work MUST be deferred until `PLAYER_REGEN_ENABLED`.
- Bagger MUST NOT replace or hook Blizzard secure code in ways that spread taint (prefer
  `hooksecurefunc` over overwriting globals; never overwrite Blizzard globals).
- Item-use buttons MUST use secure templates so clicking an item still works in combat.

Rationale: taint errors ("action blocked by an addon") make the default UI unusable in combat,
which is the worst failure a bag addon can cause.

### III. Non-Destructive Item Handling

- Bagger MUST NOT delete, sell, destroy, mail or equip items on its own initiative; such actions
  happen only from an explicit player click.
- Sorting/stacking MUST move items one step at a time, respect locked items
  (`ITEM_LOCK_CHANGED`), stop cleanly when interrupted (combat, vendor/bank/mail closed), and never
  leave items in an unknown state.
- Automation MUST stay within what the game permits from a single hardware event; no botting or
  unattended actions.

Rationale: players' items are irreplaceable; one lost item outweighs any convenience feature.

### IV. Lightweight Performance

- Bag updates MUST be event-driven (`BAG_UPDATE`, `BAG_UPDATE_DELAYED`, etc.) and batched or
  throttled; no full rescans in `OnUpdate`.
- Frames and buttons MUST be pooled and reused rather than recreated.
- Opening bags MUST not cause a visible frame hitch on a full inventory; memory growth during play
  MUST stay bounded (no unbounded caches or table churn per event).

Rationale: bag frames open constantly; any per-event cost is paid hundreds of times per session.

### V. Simplicity & Self-Containment

- Bagger MUST load and work with no other addons installed. Third-party libraries are allowed only
  when embedded under `Libs/` and listed in the `.toc`, with the need justified in the plan.
- Global namespace use MUST be limited to the addon table, SavedVariables and frame names
  required by the game; all other code uses locals.
- Start with the smallest feature that solves the problem (YAGNI); added options and complexity
  MUST be justified in the feature plan.

Rationale: a small, self-contained addon is easier to keep compatible with a niche client.

## Technical Constraints

- Language: Lua 5.1 as embedded in the WoW client, plus XML only where templates require it.
- Packaging: the repository root is the addon folder (linked or copied to
  `Interface/AddOns/Bagger`) with `Bagger.toc` at the root as the entry point; file load order is
  declared in the `.toc`. Spec Kit docs, tests and tooling config sit beside the addon files and
  are not loaded by the client.
- Settings persist in versioned SavedVariables (`BaggerDB` account-wide, per-character data keyed
  by realm and character). Every schema change MUST include a migration from the prior version and
  MUST NOT wipe existing user settings.
- No network access, external processes or file I/O beyond SavedVariables (the client provides
  none, and none may be assumed).
- User-facing strings SHOULD go through a locale table to allow later localization.

## Development Workflow & Quality Gates

- Features follow the Spec Kit flow: `/speckit-specify` → `/speckit-plan` → `/speckit-tasks` →
  `/speckit-implement`. Plans MUST include a Constitution Check against Principles I–V.
- Lua code MUST pass `luacheck` (configured with the WoW globals used) with no warnings before
  merge.
- Pure logic (sorting order, filters, search parsing, SavedVariables migrations) MUST be kept in
  functions free of WoW API calls so it can be unit-tested outside the client (e.g. with `busted`).
- Every feature MUST have an in-game manual test checklist covering: login/reload with no Lua
  errors (BugSack or `/console scriptErrors 1`), opening bags in and out of combat, a full
  inventory, bank/vendor/mail interactions, and an interrupted sort.
- A release MUST bump `## Version:` in the `.toc` and record changes in a changelog.

## Governance

- This constitution supersedes other practices for Bagger. Plans, tasks and reviews MUST verify
  compliance; any deviation MUST be recorded with its justification in the plan's Complexity
  Tracking section.
- Amendments are made through `/speckit-constitution`, documented in the Sync Impact Report and
  committed together with any changes needed to keep existing specs and plans consistent.
- Versioning follows semantic versioning: MAJOR for removing or redefining a principle, MINOR for
  a new principle or section or materially expanded guidance, PATCH for clarifications and wording.
- Compliance is reviewed at every `/speckit-plan` (Constitution Check) and `/speckit-analyze` run.

**Version**: 1.0.3 | **Ratified**: 2026-12-17 | **Last Amended**: 2026-12-20
