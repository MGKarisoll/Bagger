# Bagger

World of Warcraft addon for the **WoW Forever** client: one combined bag window with
colour-coded item categories. Lua 5.1 (WoW-embedded), no third-party libraries.

The governing document is [.specify/memory/constitution.md](.specify/memory/constitution.md).
Read it before designing or reviewing anything; when this file and the constitution disagree,
the constitution wins. Amend it only through `/speckit-constitution`.

## Layout

- `Bagger/` — the shipped addon folder (the only thing installed into `Interface/AddOns`).
  Entry point and file load order: `Bagger/Bagger.toc`. A new `.lua` file does nothing until it
  is listed there.
- `Bagger/Logic/` — pure logic, no WoW API calls, unit-tested with busted.
- `tests/unit/*_spec.lua` — busted specs; `tests/helpers/load.lua` loads a Logic file outside the game.
- `specs/NNN-feature/` — Spec Kit docs per feature (spec, plan, research, data-model, contracts,
  quickstart, tasks). Contracts in `contracts/` are the source of truth for module APIs and the
  SavedVariables schema.
- `.specify/` — Spec Kit templates and scripts. Don't hand-edit generated templates.

## Commands

```bash
luacheck Bagger/   # must report 0 warnings, 0 errors
busted             # runs tests/unit
```

Run both after every Lua change. If either tool is missing, say so rather than skipping silently.
There is no way to run the game here: anything that needs the client goes on the in-game checklist
(`specs/*/quickstart.md` §4) for the user to verify.

## Workflow

- New features go through Spec Kit: `/speckit-specify` → `/speckit-plan` → `/speckit-tasks` →
  `/speckit-implement`. Implement from `tasks.md`, tick tasks off as they land, and don't add
  scope the spec doesn't ask for.
- Any deviation from a constitution principle goes in the plan's Complexity Tracking section with
  its justification.
- **Branch names are the user's choice.** Whenever a new branch is needed (the user asks for
  one, or a step such as `/speckit-specify` would create one), don't pick a name yourself:
  suggest 2–4 names with the `AskUserQuestion` tool (options are selectable; the user can also
  type their own), then create the branch with exactly the name they chose. Follow the existing
  conventions in the suggestions: `NNN-short-feature-name` for Spec Kit features (next number
  after the highest in `specs/`), otherwise `type/short-description` (`fix/…`, `docs/…`,
  `chore/…`). For Spec Kit, pass the chosen name to
  `.specify/scripts/bash/create-new-feature.sh` via `--number N --short-name <name>` so the
  script doesn't generate its own.
- Commits use Conventional Commits (`feat:`, `fix:`, `docs(spec):`, `test:`, `chore:` …).
- A release bumps `## Version:` in `Bagger.toc` and adds a `CHANGELOG.md` entry.

## Hard rules (summary of the constitution — see it for detail)

1. **Client API fidelity.** Use only APIs that exist in the WoW Forever client. Anything
   Retail-only (`C_Container`, `C_Item`, …) needs a feature check and a fallback, routed through
   `ns.Compat`. Never assume an API exists: if unsure, add a `/run` check to the quickstart and
   ask the user to run it in game.
2. **Combat-safe, taint-free.** No protected calls or frame moves/shows/hides on secure frames
   during `InCombatLockdown()` — defer to `PLAYER_REGEN_ENABLED`. Use `hooksecurefunc`; never
   overwrite Blizzard globals. Item buttons use the secure container item template.
3. **Never act on items** (sell, delete, use, equip, mail, move) except from the player's click.
4. **Event-driven and pooled.** Batch on `BAG_UPDATE_DELAYED`; no `OnUpdate` polling; reuse
   frames from pools; no unbounded caches.
5. **Self-contained.** Globals are limited to `BaggerFrame`, `BaggerDB`, `SLASH_BAGGER1` and
   names the game requires; everything else is `local` or on the addon table (`local _, ns = ...`).

## Client facts

- The user's client is **ruRU**. Item class/subclass *names* are Russian and include
  post-vanilla subclasses. Classify by **numeric** class/subclass IDs, never by localized strings.
  enUS must behave identically.
- The client build and `## Interface:` value are still a `TODO(INTERFACE_VERSION)`; `/bagger debug`
  prints them once the addon is installed.
- User-facing strings go through `ns.L` (`Bagger/Locale/enUS.lua`, overridden by `ruRU.lua`).
