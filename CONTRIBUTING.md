# Contributing

Players, educators, people who do these jobs, translators and developers are welcome. To report a problem or suggest something, [open an issue](https://github.com/02perstack/under-new-management/issues/new/choose).

## Set up

You need Python 3.11 or later (the harness uses the standard library only; the art, audio and web-smoke tools need the packages in `harness/requirements-tools.txt`) and the Godot 4.7.2 console build. Set `GODOT_BIN` if Godot is not on your path.

```text
python -m harness trace
python -m unittest discover -s harness/tests -q
python -m harness verify --jobs 2
```

## Workflow

1. Pick an issue, or open one that says what will be true when it is done.
2. Branch from `main`: `feature/...`, `fix/...`, `docs/...` or `chore/...`.
3. Make one logical change, with a test for new behaviour.
4. Run the three commands above. Never make a test pass by hiding its error.
5. Open a pull request. `main` is protected: the `verify` and `package` checks must pass.

Use a closing keyword only when the whole issue is met.

## Planning with Cairn

GitHub issues are the backlog, and Cairn (a Claude Code plugin) is how coding agents plan and deliver them. Cairn keeps nothing outside GitHub: plans, decisions and progress live in issues, comments and pull requests.

| Kind | Marked by | Title | Parent |
| --- | --- | --- | --- |
| Epic | `epic` label | An outcome for one persona: "Trainers can run a group workshop" | none |
| Feature | Feature type and `feature` label | One capability: "A trainer can export a cohort's results" | its epic, as a native sub-issue |
| Task | Task type and `task` label | One engineering step: "Add the cohort export button" | its feature |
| Bug | Bug type and `bug` label | What goes wrong for the player | a feature or none |

1. **An idea is not tracked until it has an issue.** Documents in [docs/planning](docs/planning) are inputs and proposals, never approved scope. When the owner approves an item, it becomes an issue, and the document gets that issue number next to the item.
2. **Order of work:** plan the epic, break it into features, record the epic's architecture (one `<!-- cairn key=architecture -->` comment on the epic), break a feature into tasks, then build. Each feature is one pull request, and each task is a commit on it.
3. **Decisions go on the issue,** as `**Decision:**`, `**Question:**` or `**Blocked:**` comments. Never edit a posted comment; post a new one.
4. **A pull request that finishes part of an issue says `Part of #n`,** never a closing word.
5. **Issue states stay current.** After merging, run `python harness/issue_status.py --write`. It labels every open issue and updates its one status comment (the only comment edited in place). Set `status:waiting-person`, `status:waiting-decision` or `status:deferred` by hand, and remove it by hand when it no longer applies.

Ask in plain words: "plan this idea: …", "break down epic #102", "design the architecture for epic #102", "break down feature #145", "work on #145", "is #1104 ready?", "prepare a release". Cairn asks before it merges or publishes.

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/): `type: what changed`, where type is `feat`, `fix`, `docs`, `test`, `refactor`, `perf`, `ci` or `chore`. Say what changed for the reader, for example `fix: keep the floor from redrawing while paused`.

## Release routine

There are no published releases yet. Each one follows these steps.

1. Set `config/version` in `project.godot` and add a [CHANGELOG](CHANGELOG.md) entry.
2. Merge to `main` with checks passing. Content review follows [docs/REVIEW_POLICY.md](docs/REVIEW_POLICY.md).
3. Build with `./Build-Windows.ps1` (see [build instructions](docs/DEPLOY.md)).
4. Tag the commit and publish a GitHub release, marked pre-release until the [release checklist](docs/V1_RELEASE_CHECKLIST.md) is met. The maintainer approves publishing.

## Test isolation

Test suites refuse to run against a real player profile. `python -m harness verify` isolates them for you. To run one suite, point `APPDATA`, `LOCALAPPDATA`, `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` at a folder under `harness/runtime/`, then:

```text
godot --headless --path . --script tests/NAME_tests.gd
```

Never commit credentials, personal data or real business data.

## Code rules

- In `Simulation.systems()`, register new save systems before `site placement`, which must stay last.
- Script file names must be unique across `game/`.
- Every new interface string needs a Spanish entry in `game/ui/localization_es.gd`.
- Every case in `Training/cases/*.json` needs a note in `Training/cases/notes/`.
- Data JSON that is not a scenario goes in `NOT_SCENARIOS` in `tests/economy_balance_tests.gd`.
- Commit the `.uid` files Godot creates for new scripts.
- A paused, unchanged floor must not redraw.
- In tests, find controls by text, not by position.
- In `harness/requirements.json` and `harness/config.json`, resolve conflicts by hand and keep both sides. Keep `godot_suites` sorted and matching the test files, and give new rows the next free `ACC-` id.

## Words on screen

An **order** is what a customer asks for (never a "job"). A **batch** is the parts of an order worked and moved together. A **promise** is the order's due minute. Show long durations with `L.duration`.

## Coding agents

Agents also read [CLAUDE.md](CLAUDE.md) for where requirements, decisions and evidence live.
