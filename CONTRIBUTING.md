# Make your first change

**This page is all you need for a small change.** The checks and the reviewer tell you if something more is needed. You do not have to know the project, and you do not have to write code.

Issues and pull requests are public. Leave out names, employers, client details and real incident records. The [code of conduct](CODE_OF_CONDUCT.md) holds for everybody.

## A word or a sentence, in your browser

Nothing to install. You need a free GitHub account.

1. Open the page that is wrong, for example one of the [guides](docs/README.md). Press the pencil, **Edit this file**. GitHub makes a copy of your own.
2. Change the text and press **Commit changes**, then **Propose changes**.
3. Press **Create pull request**. Say in one sentence what was wrong. Empty boxes in the form are fine.
4. The checks start, or wait until the maintainer lets them run: GitHub asks for that the first time. Everything that follows, such as questions and the answer, is on that page.

## Something in the game, on your computer

1. Install Git, [Python](https://www.python.org/downloads/) 3.11 or later and [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/). Set `GODOT_BIN` to the full path of Godot's console program.
2. Press **Fork** on GitHub, clone your copy and make a branch.
3. Make one change. Open the project in Godot and press F5 to look at it.
4. Run these two in the project folder. For a change in the game also run the test that belongs to it, by its name in `tests/`:

```text
python -m harness trace
python -m unittest discover -s harness/tests -q
python -m harness suite change_rule
```

   For many tests at once, `python -m harness quick --changed` is faster: it runs every test that names a file you changed.

5. Push your branch and open a pull request. The longer tests run on GitHub.

## When a check is red

That is normal, and nothing is broken for anybody else. Open **Details** beside the red check. The last lines say which check failed and why.

| It says | Do this |
| --- | --- |
| `no Spanish for …` | Add the pair to `game/ui/localization_es.gd`, or say in the pull request that you do not speak Spanish |
| `this test suite is not listed` | Add its name where the message says |
| anything you do not understand | Ask in the pull request. You do not have to solve it alone |

## No idea what to change?

- Take a [small first task](https://github.com/02perstack/under-new-management/labels/good%20first%20issue). Some need no code.
- [Report](https://github.com/02perstack/under-new-management/issues/new/choose) what confused you, what broke, or a wrong translation. The [playtest questions](Training/Playtest-feedback.md) help.
- If you do one of the jobs in the game, say what is wrong about it. To check a lesson, open an issue that says what you know about: you get [one page with every line](docs/REVIEW_POLICY.md#how-a-review-is-done-and-recorded) and do not need the game.
- Try a [training session](docs/INTRO_SESSION.md), or write a [lesson](docs/METHOD_MODULES.md). Lessons are data files, not code.

Bigger plans? The [rules for larger changes](docs/CONTRIBUTOR_RULES.md) say where things are and how the project works. Nobody needs them for a first change.
