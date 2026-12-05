# Work in Motion

**An isometric factory game and management training simulator.**

[![Verification](https://github.com/02perstack/work-in-motion-/actions/workflows/harness.yml/badge.svg?branch=main)](https://github.com/02perstack/work-in-motion-/actions/workflows/harness.yml)
[![Godot 4.7](https://img.shields.io/badge/Godot-4.7.2-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org/download/archive/4.7.2-stable/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

![Heavy fabrication hall up close: crew and forklifts move steel between a plasma table, tube laser, press brake, roll former, weld booths and a powder-coat booth under an overhead crane](docs/media/heavy-fabrication.gif)

Build a workshop, lead a crew and fulfil orders. Then test a decision the honest way: copy your factory as a **Ghost** baseline, change one thing, and watch both timelines run the same shift side by side.

It plays as a game, and it works as a discussion exercise for managers and supervisors. The [workshop pack](Training/Workshop.md) has ready-made cases and facilitation notes.

## Features

- **Isometric factory floor.** Place, move and service machines, and draw belts and marked aisles. Crew find their own routes around obstacles.
- **Ghost comparison.** Fork the factory before a change, then compare deliveries, lateness, travel and cash against the untouched plan.
- **Campaign.** Choose a starting factory and difficulty, meet each chapter's commitment, and fund expansions with the cash and trust you earn.
- **People.** Named workers have their own qualifications. You hire, train, cross-train, coach and schedule breaks.
- **Materials, quality and cash.** Buy stock and kits with real lead times. Contain quality failures. Follow every order from dispatch through transit to an unpaid invoice.
- **Site designer.** Recreate a real workplace in the site designer: floor shape, entries, routes, roster, process times and disruptions. Save it as JSON and share it.
- **Experiments and reports.** Run paired stress trials and export readable HTML, CSV and JSON comparisons.
- **Accessible by default.** Keyboard and mouse are the approved V1 input scope; floor keys can be remapped. Gamepad support is experimental pending physical-device acceptance. It has large text, reduced motion, captions, and an English and a pilot Spanish interface.

Four showcase workplaces ship with the game (**New game → Workshop scenarios**):

| | |
|---|---|
| ![Electronics Assembly: pick-and-place, reflow and soldering stations on a blue ESD cleanroom floor, with a white QC lab beyond](docs/media/electronics-assembly.gif) | ![Food Packaging Plant: a paced packing line, parts washer, drying rack and leak test rig, with a receiving check area and QC lab](docs/media/food-packaging.gif) |
| **Electronics Assembly:** ESD cleanroom, kitting and QC lab | **Food Packaging Plant:** packing line, wash, dry and leak test |
| ![Distribution Centre: two inbound dock doors, forklifts, a reach truck, an order picker and a tugger train beside pallet racking](docs/media/distribution-centre.gif) | ![Heavy Fabrication overview: an L-shaped hall with a steel yard, weld bay crane, maintenance bay and tool crib](docs/media/heavy-fabrication-overview.png) |
| **Distribution Centre:** dock doors, racking and a mixed fleet | **Heavy Fabrication:** L-shaped hall, weld bay crane and steel yard |

## Play

There is no packaged release yet. To play from source:

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/).
2. Clone this repository, import `project.godot` in Godot and press **F5**.

To build the Windows game or the browser version yourself, see [DEPLOY.md](docs/DEPLOY.md).

## Quick start: your first experiment

From the title screen, choose **New game → Workshop scenarios → Two Loads, One Dock**.

1. While the shift is paused, click **Fork baseline**.
2. Click the teal assembly station and choose **Relocate**. Then pick a clear tile closer to receiving and cutting. Relocation costs $100, and the station's front service tile must stay reachable.
3. Press **Run**, and try 4× or 12× speed.
4. Click any order to see why it is where it is. Compare deliveries, late deliveries, travel and cash with the baseline.
5. Restart and try something else: a second assembly station, a different WIP limit, dispatch priorities or cross-training.

New players can also start with **New game → Guided First Shift**.

## Controls

| Key | Action |
|---|---|
| Space | Run or pause |
| Arrow keys / mouse wheel | Pan / zoom |
| Home | Reset the view |
| Q / E | Rotate the camera |
| F | Walk the floor as the owner |
| V | Show routes |
| R | Rotate the item being placed |
| Esc | Cancel placement |

You can remap the floor keys in **Settings → Controls**. The in-game **Field guide** explains the operating assumptions.

## For trainers

[Training/Workshop.md](Training/Workshop.md) gives a 35-minute session plan (brief, predict, run, debrief, transfer) and more than a dozen ready-made cases. You can also open your own scenario JSON from **Business → Workplace scenario import**.

## Development

The game is plain GDScript. `game/sim` holds the rules and never touches the screen. [docs/README.md](docs/README.md) explains the layout and code conventions, and [CONTRIBUTING.md](CONTRIBUTING.md) explains the workflow.

Run every check the way CI does. You need Python 3.11+ and Godot 4.7.2 on `PATH`, or set `GODOT_BIN`:

```
python -m harness verify
```

The harness runs each suite in an isolated profile, so your own saves are never touched.

## Saves and support

- Windows saves live in `%APPDATA%\Godot\app_userdata\Factory - Fork — First Shift`. The folder keeps the project's old name, so older saves still load.
- Browser saves stay in that browser's storage. **Menu → Save → Export portable save…** moves a save between machines.
- See [LAUNCH_GUIDE.md](docs/LAUNCH_GUIDE.md) and [SUPPORT_GUIDE.md](docs/SUPPORT_GUIDE.md). Please report bugs as [issues](https://github.com/02perstack/work-in-motion-/issues/new/choose).

## Limitations

The model is deterministic, and its costs and timings are illustrative. It is good for comparing decisions. It is not a forecast until you calibrate it against your own operation. Balance has been checked by scripted runs, not yet by human playtests. [KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md) has the full list. Development is tracked in [native GitHub issues](https://github.com/02perstack/work-in-motion-/issues), with [repository development entry point](CLAUDE.md), [backlog reference](docs/BACKLOG.md) and [V1 release checklist](docs/V1_RELEASE_CHECKLIST.md).

## Licence

Work in Motion is released under the [MIT License](LICENSE). It is built with the [Godot Engine](https://godotengine.org) (MIT) and uses the Baloo 2 and Nunito fonts (SIL OFL 1.1). See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
