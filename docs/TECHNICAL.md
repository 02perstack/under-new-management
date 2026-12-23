# For technical reviewers

| Area | What is there |
| --- | --- |
| Game | About 96,000 lines of GDScript: [simulation](../game/sim), [interface](../game/ui), [isometric rendering](../game/render), [site planner](../game/planner) |
| Testing | 369 Godot suites (about 56,000 more lines of GDScript) and a [Python harness](../harness) that traces requirements to tests |
| How it is built | Most code and documents are written with AI coding agents (Claude Code) under the owner's direction, one pull request at a time, each checked by the harness in CI. [CLAUDE.md](../CLAUDE.md) is the agents' entry point; work is planned as GitHub issues with [Cairn](../CONTRIBUTING.md#planning-with-cairn) |
| CI/CD | [GitHub Actions](../.github/workflows) verifies, packages and browser-tests changes to the game |
| Accessibility | Keyboard-only play, text sizes, reduced motion, remappable keys ([what is not tested](ACCESSIBILITY.md)) |
| Localisation | English, a Spanish pilot and installable translation packs |

```mermaid
flowchart LR
  Data["Cases and packs<br>Training/*.json"] --> Sim["Simulation<br>game/sim"]
  Player --> UI["Interface and floor<br>game/ui, game/render, game/planner"]
  UI --> Sim
  Sim --> UI
  Sim --> Ghost["Ghost: a second copy<br>for comparing plans"]
  Sim --> Saves["Saves and exports"]
  Tests["tests/ and harness/"] -.verify.-> Sim
  Tests -.verify.-> UI
```

## Try it

Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), then:

```text
git clone https://github.com/02perstack/under-new-management.git
godot --headless --path under-new-management --import
godot --path under-new-management
```

Choose **Learn**, then the first shift guide. The second command is needed once. `godot` means the Godot program; use its full path if it is not on yours.

To run the tests (Python 3.11 or later): `python -m harness verify --jobs 2`. Some suites check timing and can fail on a busy machine.
