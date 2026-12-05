# Where things are

| Folder | Holds |
|---|---|
| `game/main.gd` | The running game. `main.tscn` in the project root starts it. |
| `game/sim` | Rules and state: orders, people, money, stock, vehicles, site layout rules, scenarios, saves. Nothing here imports a screen, except text lookups in `game/ui/localization.gd`. |
| `game/ui` | Screens, HUD, dialogs, localisation and theme. |
| `game/planner` | Site designer and scenario editor screens. |
| `game/render` | Floor, crew and machine drawing. |
| `game/audio` | Sound and music. |
| `tests` | Godot test suites, one per file. |
| `harness` | Verification, evidence and release tools. |
| `Art`, `Audio`, `Catalogue`, `Training` | Assets and data. |
| `docs` | Current guides and plans. `docs/archive` keeps past release notes and status files. |

Requirements, acceptance plans and review records may name a file alone, such as `simulation.gd`. The harness
finds it in these folders, so script names must stay unique.

# Code conventions

- **No warnings.** Every script loads without a warning under Godot's default warning settings. Integer division is
  intended throughout (minutes, tiles, counts), so that one warning is switched off in `project.godot`.
- **Declared return types** on functions, `-> void` when nothing is returned.
- **Simulation first.** `game/sim` never imports a screen; only text comes from `game/ui/localization.gd`.
  `harness/tests/test_layout.py` enforces this.
- **Shared pieces rather than copies:** `game/ui/desk_page.gd` for the management desks,
  `game/planner/scenario_editor_dialog.gd` for the scenario editors, `game/ui/dialog_fit.gd` for short dialogs and
  `game/ui/nodes.gd` for clearing containers.
- **Imports at the top** of each file as named constants. A `load()` inside a function is kept only where a top-level
  preload would close an import cycle (shipping, experiment, room abilities) or where a desk is deliberately loaded
  on first use (main.gd).
- **Tests** extend `tests/test_case.gd` for the shared `check()`, `failures` and `checks`, and print their own PASS line.
- **No work per frame that only changes per tick:** `main.gd` takes alert and sound snapshots only when a tick is due
  and rebuilds its music and soundscape readings only when the clock or camera changes.
- **Named colours:** theme colours come from `game/ui/ui_theme.gd`; colours a drawing file repeats are named at its top.

# Development information

[Development entry point](../CLAUDE.md) defines authority and selective retrieval. [Programme reconciliation](programme/README.md) is a dated audit overlay; [research handover](research/implementation-readiness/README.md) preserves historical snapshots and support tools; [planning proposals](planning/cairn-expansion/README.md) are not approved release scope. Do not rename runtime paths without checking Godot and harness dependencies.
