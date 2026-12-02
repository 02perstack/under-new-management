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
- **Imports at the top** of each file as named constants, never inside functions.
- **Named colours:** theme colours come from `game/ui/ui_theme.gd`; colours a drawing file repeats are named at its top.
